// Core logic for the send-push-notification Supabase Edge Function.
// Kept runtime-agnostic (Web Standard crypto/fetch) so it runs in Deno and can
// also be unit-tested directly without mocking Deno globals.

export interface ServiceAccountCredentials {
  project_id: string;
  client_email: string;
  private_key: string;
  token_uri?: string;
}

export interface DeviceTokenRow {
  id?: string;
  installation_id: string;
  platform?: string | null;
  updated_at?: string | null;
}

export interface NotificationRecord {
  id: string;
  user_id: string;
  title: string;
  body: string;
  application_id?: string | null;
  is_read?: boolean;
  push_status?: string | null;
  push_error?: string | null;
  push_attempted_at?: string | null;
  push_sent_at?: string | null;
  push_retry_count?: number;
}

export interface ClaimNotificationOptions {
  staleAfterSeconds: number;
  maxAttempts: number;
  allowFailedRetry: boolean;
}

export type ClaimNotificationResult =
  | { claimed: true; record: NotificationRecord }
  | {
    claimed: false;
    reason:
      | "not_found"
      | "already_processed"
      | "in_progress"
      | "max_retries_exceeded";
  };

export interface PushStore {
  isAdminUser(jwt: string): Promise<boolean>;
  getNotificationById(id: string): Promise<NotificationRecord | null>;
  insertNotification(input: {
    user_id: string;
    title: string;
    body: string;
    application_id: string | null;
    push_status: string;
    push_retry_count: number;
    push_attempted_at: string;
  }): Promise<NotificationRecord>;
  claimNotificationForPush(
    id: string,
    options: ClaimNotificationOptions,
  ): Promise<ClaimNotificationResult>;
  findRecoverableNotifications(
    limit: number,
    staleAfterSeconds: number,
    maxAttempts: number,
  ): Promise<NotificationRecord[]>;
  updateNotificationPushState(
    id: string,
    state: {
      push_status: "sent" | "partial" | "failed" | "no_device";
      push_error: string | null;
      push_attempted_at: string;
      push_sent_at: string | null;
    },
  ): Promise<void>;
  getDeviceTokensByUserId(userId: string): Promise<DeviceTokenRow[]>;
  deleteDeviceToken(userId: string, installationId: string): Promise<void>;
}

export interface FcmSendResult {
  ok: boolean;
  status: number;
  messageName?: string;
  errorCode?: string;
}

export interface FcmTransport {
  sendToFid(params: {
    projectId: string;
    fid: string;
    title: string;
    body: string;
    data: Record<string, string>;
  }): Promise<FcmSendResult>;
}

export interface AuthEnv {
  webhookSecret?: string | null;
  serviceRoleKey?: string | null;
}

export type AuthOutcome =
  | { authorized: true; mode: "webhook_secret" | "service_role" | "admin_jwt" }
  | { authorized: false; status: 401 | 403; error: string };

export type ParsedPushRequest =
  | {
    kind: "skip";
    reason: string;
  }
  | {
    kind: "recover";
    limit: number;
  }
  | {
    kind: "dispatch";
    source: "webhook" | "direct";
    userId: string;
    title: string;
    body: string;
    applicationId: string | null;
    notificationId: string | null;
    persistNotification: boolean;
    allowFailedRetry: boolean;
    data: Record<string, string>;
  };

export interface DeviceDeliveryReport {
  installation_id_prefix: string;
  platform: string | null;
  ok: boolean;
  status: number;
  message_name?: string;
  error_code?: string;
  token_removed?: boolean;
}

export interface PushExecutionResult {
  status: number;
  body: Record<string, unknown>;
}

export class NotificationStateError extends Error {
  constructor(message: string) {
    super(message);
    this.name = "NotificationStateError";
  }
}

export const MAX_REQUEST_BODY_BYTES = 16 * 1024;
export const DEFAULT_STALE_PROCESSING_SECONDS = 300;
export const DEFAULT_MAX_PUSH_ATTEMPTS = 3;
export const MAX_TITLE_LENGTH = 200;
export const MAX_BODY_LENGTH = 1000;
export const MAX_DATA_KEYS = 20;
export const MAX_DATA_KEY_LENGTH = 64;
export const MAX_DATA_VALUE_LENGTH = 256;
export const MAX_RECOVERY_BATCH_LIMIT = 50;

const UUID_REGEX =
  /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const DATA_KEY_REGEX = /^[a-zA-Z0-9_.-]+$/;
const RESERVED_FCM_DATA_KEYS = new Set(["from", "notification", "message_type"]);

const FCM_SCOPE = "https://www.googleapis.com/auth/firebase.messaging";
const DEFAULT_TOKEN_URI = "https://oauth2.googleapis.com/token";

export function isValidUuid(value: unknown): value is string {
  return typeof value === "string" && UUID_REGEX.test(value.trim());
}

/**
 * Redacts JWTs, bearer tokens, and PEM blocks before logging internally.
 */
export function sanitizeForLog(message: string): string {
  return message
    .replace(/Bearer\s+[A-Za-z0-9\-._~+/]+=*/gi, "Bearer [REDACTED]")
    .replace(/eyJ[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+/g, "[REDACTED_JWT]")
    .replace(/-----BEGIN[^-]+-----[\s\S]*?-----END[^-]+-----/g, "[REDACTED_PEM]")
    .slice(0, 300);
}

/**
 * Constant-time UTF-8 string comparison to prevent timing side-channels
 * on webhook secrets or service role keys.
 */
export function constantTimeEqual(a: string, b: string): boolean {
  const encoder = new TextEncoder();
  const bytesA = encoder.encode(a);
  const bytesB = encoder.encode(b);

  if (bytesA.length !== bytesB.length) {
    return false;
  }

  let diff = 0;
  for (let i = 0; i < bytesA.length; i++) {
    diff |= bytesA[i] ^ bytesB[i];
  }
  return diff === 0;
}

export function extractBearerToken(authHeader: string | null): string | null {
  if (!authHeader) return null;
  const match = authHeader.match(/^Bearer\s+(.+)$/i);
  if (!match) return null;
  const token = match[1].trim();
  return token.length > 0 ? token : null;
}

export async function authorizeRequest(
  headers: Headers,
  env: AuthEnv,
  store: Pick<PushStore, "isAdminUser">,
): Promise<AuthOutcome> {
  const hasWebhookHeader = headers.has("x-webhook-secret");
  const webhookHeader = headers.get("x-webhook-secret")?.trim() ?? "";
  const configuredWebhookSecret = env.webhookSecret?.trim() ?? "";

  if (hasWebhookHeader) {
    if (
      configuredWebhookSecret.length > 0 &&
      webhookHeader.length > 0 &&
      constantTimeEqual(webhookHeader, configuredWebhookSecret)
    ) {
      return { authorized: true, mode: "webhook_secret" };
    }

    return {
      authorized: false,
      status: 401,
      error: "Unauthorized: missing or invalid credentials.",
    };
  }

  const bearerToken = extractBearerToken(headers.get("authorization"));
  const configuredServiceRole = env.serviceRoleKey?.trim() ?? "";

  if (
    configuredServiceRole.length > 0 &&
    bearerToken !== null &&
    constantTimeEqual(bearerToken, configuredServiceRole)
  ) {
    return { authorized: true, mode: "service_role" };
  }

  if (bearerToken !== null) {
    try {
      const isAdmin = await store.isAdminUser(bearerToken);
      if (isAdmin) {
        return { authorized: true, mode: "admin_jwt" };
      }
      return {
        authorized: false,
        status: 403,
        error: "Forbidden: admin role or internal webhook secret required.",
      };
    } catch {
      return {
        authorized: false,
        status: 401,
        error: "Unauthorized: missing or invalid credentials.",
      };
    }
  }

  return {
    authorized: false,
    status: 401,
    error: "Unauthorized: missing or invalid credentials.",
  };
}

export function validateAndSanitizeDataMap(
  input: unknown,
  extras: Record<string, string | null | undefined>,
): { ok: true; value: Record<string, string> } | { ok: false; error: string } {
  const result: Record<string, string> = {};

  if (input !== undefined && input !== null) {
    if (typeof input !== "object" || Array.isArray(input)) {
      return { ok: false, error: "Field data must be a JSON object." };
    }

    const entries = Object.entries(input as Record<string, unknown>);
    if (entries.length > MAX_DATA_KEYS) {
      return {
        ok: false,
        error: `Field data exceeds maximum of ${MAX_DATA_KEYS} keys.`,
      };
    }

    for (const [key, value] of entries) {
      if (
        key.length === 0 ||
        key.length > MAX_DATA_KEY_LENGTH ||
        !DATA_KEY_REGEX.test(key)
      ) {
        return { ok: false, error: "Field data contains an invalid key." };
      }

      const lowerKey = key.toLowerCase();
      if (
        RESERVED_FCM_DATA_KEYS.has(lowerKey) ||
        lowerKey.startsWith("google.") ||
        lowerKey.startsWith("gcm.")
      ) {
        return { ok: false, error: `Field data uses reserved key "${key}".` };
      }

      if (value === null || value === undefined) continue;
      const stringValue = typeof value === "string"
        ? value
        : JSON.stringify(value);
      if (stringValue.length > MAX_DATA_VALUE_LENGTH) {
        return {
          ok: false,
          error: `Field data value for "${key}" exceeds ${MAX_DATA_VALUE_LENGTH} characters.`,
        };
      }
      result[key] = stringValue;
    }
  }

  for (const [key, value] of Object.entries(extras)) {
    if (typeof value === "string" && value.length > 0) {
      result[key] = value;
    }
  }

  return { ok: true, value: result };
}

export function parsePushRequest(
  rawBody: unknown,
): { ok: true; value: ParsedPushRequest } | { ok: false; error: string } {
  if (!rawBody || typeof rawBody !== "object" || Array.isArray(rawBody)) {
    return { ok: false, error: "Request body must be a JSON object." };
  }

  const payload = rawBody as Record<string, unknown>;

  // 1. Recovery sweep invocation
  if ("action" in payload) {
    if (payload.action !== "recover") {
      return { ok: false, error: "Unsupported action." };
    }

    let limit = 20;
    if (payload.limit !== undefined) {
      if (
        typeof payload.limit !== "number" ||
        !Number.isInteger(payload.limit) ||
        payload.limit < 1 ||
        payload.limit > MAX_RECOVERY_BATCH_LIMIT
      ) {
        return {
          ok: false,
          error: `Field limit must be an integer between 1 and ${MAX_RECOVERY_BATCH_LIMIT}.`,
        };
      }
      limit = payload.limit;
    }

    return {
      ok: true,
      value: {
        kind: "recover",
        limit,
      },
    };
  }

  // 2. Database Webhook / pg_net trigger payload
  if (typeof payload.type === "string" && "record" in payload) {
    const eventType = payload.type.toUpperCase();
    const table = typeof payload.table === "string" ? payload.table : "notifications";

    if (table !== "notifications") {
      return {
        ok: true,
        value: {
          kind: "skip",
          reason: `Unsupported webhook table: ${table}`,
        },
      };
    }

    if (eventType !== "INSERT") {
      return {
        ok: true,
        value: {
          kind: "skip",
          reason: `Ignored ${eventType} event on notifications`,
        },
      };
    }

    const record = payload.record;
    if (!record || typeof record !== "object" || Array.isArray(record)) {
      return { ok: false, error: "Webhook payload missing valid record object." };
    }

    const rec = record as Record<string, unknown>;
    if (!isValidUuid(rec.id)) {
      return { ok: false, error: "Webhook record.id must be a valid UUID." };
    }
    if (!isValidUuid(rec.user_id)) {
      return { ok: false, error: "Webhook record.user_id must be a valid UUID." };
    }

    const title = typeof rec.title === "string" ? rec.title.trim() : "";
    const body = typeof rec.body === "string" ? rec.body.trim() : "";
    if (!title || !body) {
      return { ok: false, error: "Webhook record.title and record.body are required." };
    }
    if (title.length > MAX_TITLE_LENGTH || body.length > MAX_BODY_LENGTH) {
      return { ok: false, error: "Webhook notification title or body exceeds maximum length." };
    }

    const applicationId = rec.application_id == null
      ? null
      : isValidUuid(rec.application_id)
      ? rec.application_id.trim()
      : null;

    if (rec.application_id != null && applicationId === null) {
      return { ok: false, error: "Webhook record.application_id must be a valid UUID." };
    }

    const dataValidation = validateAndSanitizeDataMap(payload.data, {
      notification_id: rec.id.trim(),
      application_id: applicationId,
      notification_type: applicationId ? "application_status" : "activity",
    });
    if (!dataValidation.ok) {
      return dataValidation;
    }

    return {
      ok: true,
      value: {
        kind: "dispatch",
        source: "webhook",
        userId: rec.user_id.trim(),
        title,
        body,
        applicationId,
        notificationId: rec.id.trim(),
        persistNotification: false,
        allowFailedRetry: false,
        data: dataValidation.value,
      },
    };
  }

  // 3. Direct API invocation payload
  if (!isValidUuid(payload.user_id)) {
    return { ok: false, error: "Field user_id must be a valid UUID." };
  }

  const title = typeof payload.title === "string" ? payload.title.trim() : "";
  const body = typeof payload.body === "string" ? payload.body.trim() : "";
  if (!title || !body) {
    return { ok: false, error: "Fields title and body must be non-empty strings." };
  }
  if (title.length > MAX_TITLE_LENGTH || body.length > MAX_BODY_LENGTH) {
    return {
      ok: false,
      error: `Fields title (max ${MAX_TITLE_LENGTH}) or body (max ${MAX_BODY_LENGTH}) exceed allowed length.`,
    };
  }

  let applicationId: string | null = null;
  if (payload.application_id !== undefined && payload.application_id !== null) {
    if (!isValidUuid(payload.application_id)) {
      return { ok: false, error: "Field application_id must be a valid UUID." };
    }
    applicationId = payload.application_id.trim();
  }

  let notificationId: string | null = null;
  if (payload.notification_id !== undefined && payload.notification_id !== null) {
    if (!isValidUuid(payload.notification_id)) {
      return { ok: false, error: "Field notification_id must be a valid UUID." };
    }
    notificationId = payload.notification_id.trim();
  }

  if (
    payload.persist_notification !== undefined &&
    typeof payload.persist_notification !== "boolean"
  ) {
    return { ok: false, error: "Field persist_notification must be a boolean." };
  }

  if (payload.retry !== undefined && typeof payload.retry !== "boolean") {
    return { ok: false, error: "Field retry must be a boolean." };
  }

  const persistNotification =
    payload.persist_notification !== false && notificationId === null;
  const allowFailedRetry = payload.retry === true && notificationId !== null;

  const dataValidation = validateAndSanitizeDataMap(payload.data, {
    notification_id: notificationId,
    application_id: applicationId,
    notification_type: applicationId ? "application_status" : "activity",
  });
  if (!dataValidation.ok) {
    return dataValidation;
  }

  return {
    ok: true,
    value: {
      kind: "dispatch",
      source: "direct",
      userId: payload.user_id.trim(),
      title,
      body,
      applicationId,
      notificationId,
      persistNotification,
      allowFailedRetry,
      data: dataValidation.value,
    },
  };
}

export function resolveFirebaseConfig(params: {
  rawServiceAccountJson?: string | null;
  envProjectId?: string | null;
}):
  | { ok: true; credentials: ServiceAccountCredentials; projectId: string }
  | { ok: false; errorCode: "FCM_CONFIG_ERROR"; safeReason: string } {
  const envProjectId = params.envProjectId?.trim() ?? "";
  if (!envProjectId) {
    return {
      ok: false,
      errorCode: "FCM_CONFIG_ERROR",
      safeReason: "FIREBASE_PROJECT_ID is not configured.",
    };
  }

  const raw = params.rawServiceAccountJson?.trim() ?? "";
  if (!raw) {
    return {
      ok: false,
      errorCode: "FCM_CONFIG_ERROR",
      safeReason: "FIREBASE_SERVICE_ACCOUNT_JSON is not configured.",
    };
  }

  try {
    const credentials = parseServiceAccountJson(raw);
    if (credentials.project_id.trim() !== envProjectId) {
      return {
        ok: false,
        errorCode: "FCM_CONFIG_ERROR",
        safeReason: "FIREBASE_PROJECT_ID does not match service account project_id.",
      };
    }

    return {
      ok: true,
      credentials,
      projectId: envProjectId,
    };
  } catch {
    return {
      ok: false,
      errorCode: "FCM_CONFIG_ERROR",
      safeReason: "Invalid Firebase service account configuration.",
    };
  }
}

export function parseServiceAccountJson(raw: string): ServiceAccountCredentials {
  const trimmed = raw.trim();
  if (!trimmed) {
    throw new Error("FIREBASE_SERVICE_ACCOUNT_JSON is empty.");
  }

  let jsonText = trimmed;
  if (!trimmed.startsWith("{")) {
    try {
      jsonText = atob(trimmed);
    } catch {
      throw new Error("Invalid base64 service account payload.");
    }
  }

  const parsed = JSON.parse(jsonText) as Partial<ServiceAccountCredentials>;
  if (
    typeof parsed.project_id !== "string" ||
    !parsed.project_id.trim() ||
    typeof parsed.client_email !== "string" ||
    !parsed.client_email.trim() ||
    typeof parsed.private_key !== "string" ||
    !parsed.private_key.includes("PRIVATE KEY")
  ) {
    throw new Error("Incomplete service account credentials.");
  }

  return {
    project_id: parsed.project_id.trim(),
    client_email: parsed.client_email.trim(),
    private_key: parsed.private_key.replace(/\\n/g, "\n"),
    token_uri: typeof parsed.token_uri === "string" && parsed.token_uri.trim()
      ? parsed.token_uri.trim()
      : DEFAULT_TOKEN_URI,
  };
}

/**
 * Builds the official FCM HTTP v1 message payload targeting a Firebase Installation ID (FID).
 * Reference: https://firebase.google.com/docs/reference/fcm/rest/v1/projects.messages
 */
export function buildFcmFidPayload(params: {
  fid: string;
  title: string;
  body: string;
  data: Record<string, string>;
}): Record<string, unknown> {
  return {
    message: {
      fid: params.fid,
      notification: {
        title: params.title,
        body: params.body,
      },
      data: params.data,
      android: {
        priority: "HIGH",
      },
      apns: {
        headers: {
          "apns-priority": "10",
        },
        payload: {
          aps: {
            sound: "default",
          },
        },
      },
    },
  };
}

export function extractFcmErrorCode(
  status: number,
  responseBody: unknown,
): string {
  if (responseBody && typeof responseBody === "object") {
    const root = responseBody as Record<string, unknown>;
    const err = root.error as Record<string, unknown> | undefined;
    if (err && typeof err === "object") {
      if (Array.isArray(err.details)) {
        for (const detail of err.details) {
          if (detail && typeof detail === "object") {
            const d = detail as Record<string, unknown>;
            if (typeof d.errorCode === "string" && d.errorCode.length > 0) {
              return d.errorCode;
            }
          }
        }
      }

      if (typeof err.status === "string" && err.status.length > 0) {
        return err.status;
      }
    }
  }

  return `HTTP_${status}`;
}

export function isUnregisteredFcmError(result: FcmSendResult): boolean {
  return result.status === 404 && result.errorCode === "UNREGISTERED";
}

function base64UrlEncode(input: Uint8Array | string): string {
  const bytes = typeof input === "string"
    ? new TextEncoder().encode(input)
    : input;
  let binary = "";
  for (let i = 0; i < bytes.length; i++) {
    binary += String.fromCharCode(bytes[i]);
  }
  return btoa(binary).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/g, "");
}

function pemToArrayBuffer(pem: string): ArrayBuffer {
  const normalized = pem
    .replace(/-----BEGIN PRIVATE KEY-----/g, "")
    .replace(/-----END PRIVATE KEY-----/g, "")
    .replace(/\s+/g, "");
  const binary = atob(normalized);
  const bytes = new Uint8Array(binary.length);
  for (let i = 0; i < binary.length; i++) {
    bytes[i] = binary.charCodeAt(i);
  }
  return bytes.buffer;
}

export async function createGoogleJwtAssertion(
  credentials: ServiceAccountCredentials,
  nowSeconds = Math.floor(Date.now() / 1000),
): Promise<string> {
  const tokenUri = credentials.token_uri || DEFAULT_TOKEN_URI;
  const header = { alg: "RS256", typ: "JWT" };
  const claimSet = {
    iss: credentials.client_email,
    scope: FCM_SCOPE,
    aud: tokenUri,
    iat: nowSeconds,
    exp: nowSeconds + 3600,
  };

  const signingInput = `${base64UrlEncode(JSON.stringify(header))}.${
    base64UrlEncode(JSON.stringify(claimSet))
  }`;

  const cryptoKey = await crypto.subtle.importKey(
    "pkcs8",
    pemToArrayBuffer(credentials.private_key),
    { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" },
    false,
    ["sign"],
  );

  const signature = await crypto.subtle.sign(
    "RSASSA-PKCS1-v1_5",
    cryptoKey,
    new TextEncoder().encode(signingInput),
  );

  return `${signingInput}.${base64UrlEncode(new Uint8Array(signature))}`;
}

export class GoogleOAuthFcmTransport implements FcmTransport {
  private readonly credentials: ServiceAccountCredentials;
  private readonly fetchImpl: typeof fetch;
  private cachedAccessToken: string | null = null;
  private cachedTokenExpiryMs = 0;

  constructor(
    credentials: ServiceAccountCredentials,
    fetchImpl: typeof fetch = fetch,
  ) {
    this.credentials = credentials;
    this.fetchImpl = fetchImpl;
  }

  private async getAccessToken(): Promise<string> {
    const now = Date.now();
    if (this.cachedAccessToken && now < this.cachedTokenExpiryMs - 60_000) {
      return this.cachedAccessToken;
    }

    const assertion = await createGoogleJwtAssertion(this.credentials);
    const tokenUri = this.credentials.token_uri || DEFAULT_TOKEN_URI;

    const response = await this.fetchImpl(tokenUri, {
      method: "POST",
      headers: {
        "Content-Type": "application/x-www-form-urlencoded",
      },
      body: new URLSearchParams({
        grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer",
        assertion,
      }),
    });

    let data: Record<string, unknown> = {};
    try {
      data = (await response.json()) as Record<string, unknown>;
    } catch {
      data = {};
    }

    if (!response.ok || typeof data.access_token !== "string") {
      throw new Error(`OAUTH_TOKEN_ERROR_${response.status}`);
    }

    const expiresInSec = typeof data.expires_in === "number" ? data.expires_in : 3600;
    this.cachedAccessToken = data.access_token;
    this.cachedTokenExpiryMs = now + expiresInSec * 1000;
    return this.cachedAccessToken;
  }

  async sendToFid(params: {
    projectId: string;
    fid: string;
    title: string;
    body: string;
    data: Record<string, string>;
  }): Promise<FcmSendResult> {
    const accessToken = await this.getAccessToken();
    const url =
      `https://fcm.googleapis.com/v1/projects/${encodeURIComponent(params.projectId)}/messages:send`;

    const response = await this.fetchImpl(url, {
      method: "POST",
      headers: {
        Authorization: `Bearer ${accessToken}`,
        "Content-Type": "application/json; charset=utf-8",
      },
      body: JSON.stringify(
        buildFcmFidPayload({
          fid: params.fid,
          title: params.title,
          body: params.body,
          data: params.data,
        }),
      ),
    });

    let parsedBody: unknown = null;
    try {
      parsedBody = await response.json();
    } catch {
      parsedBody = null;
    }

    if (response.ok) {
      const name = parsedBody && typeof parsedBody === "object"
        ? (parsedBody as Record<string, unknown>).name
        : undefined;
      return {
        ok: true,
        status: response.status,
        messageName: typeof name === "string" ? name : undefined,
      };
    }

    return {
      ok: false,
      status: response.status,
      errorCode: extractFcmErrorCode(response.status, parsedBody),
    };
  }
}

function maskInstallationId(fid: string): string {
  if (fid.length <= 8) return `${fid.slice(0, 3)}***`;
  return `${fid.slice(0, 6)}...${fid.slice(-4)}`;
}

async function persistNotificationPushStateOrThrow(
  store: PushStore,
  notificationId: string,
  state: {
    push_status: "sent" | "partial" | "failed" | "no_device";
    push_error: string | null;
    push_attempted_at: string;
    push_sent_at: string | null;
  },
): Promise<void> {
  try {
    await store.updateNotificationPushState(notificationId, state);
  } catch (err) {
    throw new NotificationStateError(
      `Failed to update notification state: ${
        err instanceof Error ? sanitizeForLog(err.message) : "unknown error"
      }`,
    );
  }
}

/**
 * Orchestrates notification persistence, atomic idempotency claiming,
 * multi-device FID resolution, FCM HTTP v1 delivery, stale FID cleanup,
 * and strict push status tracking.
 */
export async function executePushDispatch(params: {
  request: Extract<ParsedPushRequest, { kind: "dispatch" }>;
  projectId: string;
  store: PushStore;
  fcm: FcmTransport;
  staleAfterSeconds?: number;
  maxAttempts?: number;
}): Promise<PushExecutionResult> {
  const {
    request,
    projectId,
    store,
    fcm,
    staleAfterSeconds = DEFAULT_STALE_PROCESSING_SECONDS,
    maxAttempts = DEFAULT_MAX_PUSH_ATTEMPTS,
  } = params;

  const attemptedAt = new Date().toISOString();
  let notificationId = request.notificationId;
  let retryCount = 1;

  // 1. Persist notification record FIRST (or atomically claim existing record)
  // so it is guaranteed to stay saved in Supabase even if push fails.
  if (notificationId !== null) {
    const claim = await store.claimNotificationForPush(notificationId, {
      staleAfterSeconds,
      maxAttempts,
      allowFailedRetry: request.allowFailedRetry,
    });

    if (!claim.claimed) {
      return {
        status: 200,
        body: {
          success: true,
          skipped: true,
          reason: claim.reason,
          notification_id: notificationId,
        },
      };
    }

    retryCount = claim.record.push_retry_count ?? 1;
  } else if (request.persistNotification) {
    // Insert with push_status='processing' and push_retry_count=1 so the DB
    // AFTER INSERT trigger (WHEN push_status = 'pending') will not double-send.
    const created = await store.insertNotification({
      user_id: request.userId,
      title: request.title,
      body: request.body,
      application_id: request.applicationId,
      push_status: "processing",
      push_retry_count: 1,
      push_attempted_at: attemptedAt,
    });
    notificationId = created.id;
  }

  const enrichedData: Record<string, string> = {
    ...request.data,
    ...(notificationId ? { notification_id: notificationId } : {}),
    ...(request.applicationId ? { application_id: request.applicationId } : {}),
  };

  // 2. Fetch and deduplicate all registered FIDs for the student user_id.
  const rawTokens = await store.getDeviceTokensByUserId(request.userId);
  const uniqueDevices = new Map<string, DeviceTokenRow>();
  for (const row of rawTokens) {
    const fid = row.installation_id?.trim();
    if (!fid || uniqueDevices.has(fid)) continue;
    uniqueDevices.set(fid, { ...row, installation_id: fid });
  }

  const devices = Array.from(uniqueDevices.values());

  if (devices.length === 0) {
    if (notificationId !== null) {
      await persistNotificationPushStateOrThrow(store, notificationId, {
        push_status: "no_device",
        push_error: null,
        push_attempted_at: attemptedAt,
        push_sent_at: null,
      });
    }

    return {
      status: 200,
      body: {
        success: true,
        notification_id: notificationId,
        user_id: request.userId,
        total_devices: 0,
        delivered: 0,
        failed: 0,
        retry_count: retryCount,
        push_status: "no_device",
        skipped_reason: "no_device_tokens",
      },
    };
  }

  // 3. Deliver push notification concurrently to every registered device (FID).
  const settlements = await Promise.allSettled(
    devices.map(async (device): Promise<DeviceDeliveryReport> => {
      try {
        const result = await fcm.sendToFid({
          projectId,
          fid: device.installation_id,
          title: request.title,
          body: request.body,
          data: enrichedData,
        });

        let tokenRemoved = false;
        if (!result.ok && isUnregisteredFcmError(result)) {
          try {
            await store.deleteDeviceToken(request.userId, device.installation_id);
            tokenRemoved = true;
          } catch (cleanupErr) {
            console.error(
              "Failed to clean up unregistered FID:",
              cleanupErr instanceof Error ? sanitizeForLog(cleanupErr.message) : "unknown",
            );
          }
        }

        return {
          installation_id_prefix: maskInstallationId(device.installation_id),
          platform: device.platform ?? null,
          ok: result.ok,
          status: result.status,
          ...(result.messageName ? { message_name: result.messageName } : {}),
          ...(result.errorCode ? { error_code: result.errorCode } : {}),
          ...(tokenRemoved ? { token_removed: true } : {}),
        };
      } catch {
        return {
          installation_id_prefix: maskInstallationId(device.installation_id),
          platform: device.platform ?? null,
          ok: false,
          status: 502,
          error_code: "TRANSPORT_ERROR",
        };
      }
    }),
  );

  const results: DeviceDeliveryReport[] = settlements.map((s) =>
    s.status === "fulfilled"
      ? s.value
      : {
        installation_id_prefix: "unknown",
        platform: null,
        ok: false,
        status: 500,
        error_code: "UNEXPECTED_ERROR",
      }
  );

  const delivered = results.filter((r) => r.ok).length;
  const failed = results.length - delivered;
  const cleanedTokens = results.filter((r) => r.token_removed === true).length;

  let pushStatus: "sent" | "partial" | "failed" = "failed";
  if (delivered > 0 && failed === 0) {
    pushStatus = "sent";
  } else if (delivered > 0 && failed > 0) {
    pushStatus = "partial";
  }

  const errorSummary = results
    .filter((r) => !r.ok)
    .map((r) => `${r.installation_id_prefix}: ${r.error_code ?? "FCM_ERROR"} (HTTP ${r.status})`)
    .join("; ");

  if (notificationId !== null) {
    await persistNotificationPushStateOrThrow(store, notificationId, {
      push_status: pushStatus,
      push_error: errorSummary.length > 0 ? errorSummary.slice(0, 1000) : null,
      push_attempted_at: attemptedAt,
      push_sent_at: delivered > 0 ? new Date().toISOString() : null,
    });
  }

  return {
    status: 200,
    body: {
      success: delivered > 0,
      notification_id: notificationId,
      user_id: request.userId,
      total_devices: devices.length,
      delivered,
      failed,
      cleaned_tokens: cleanedTokens,
      retry_count: retryCount,
      push_status: pushStatus,
      results,
    },
  };
}

export async function executeRecoverySweep(params: {
  limit: number;
  projectId: string;
  store: PushStore;
  fcm: FcmTransport;
  staleAfterSeconds?: number;
  maxAttempts?: number;
}): Promise<PushExecutionResult> {
  const staleAfterSeconds =
    params.staleAfterSeconds ?? DEFAULT_STALE_PROCESSING_SECONDS;
  const maxAttempts = params.maxAttempts ?? DEFAULT_MAX_PUSH_ATTEMPTS;

  const candidates = await params.store.findRecoverableNotifications(
    params.limit,
    staleAfterSeconds,
    maxAttempts,
  );

  const items: Array<Record<string, unknown>> = [];
  for (const row of candidates) {
    const res = await executePushDispatch({
      request: {
        kind: "dispatch",
        source: "direct",
        userId: row.user_id,
        title: row.title,
        body: row.body,
        applicationId: row.application_id ?? null,
        notificationId: row.id,
        persistNotification: false,
        allowFailedRetry: true,
        data: {
          notification_id: row.id,
          ...(row.application_id ? { application_id: row.application_id } : {}),
          notification_type: row.application_id ? "application_status" : "activity",
        },
      },
      projectId: params.projectId,
      store: params.store,
      fcm: params.fcm,
      staleAfterSeconds,
      maxAttempts,
    });
    items.push(res.body);
  }

  return {
    status: 200,
    body: {
      success: true,
      recovered_candidates: candidates.length,
      items,
    },
  };
}

export async function readBoundedJsonBody(
  req: Request,
  maxBytes = MAX_REQUEST_BODY_BYTES,
): Promise<
  | { ok: true; value: unknown }
  | { ok: false; status: 400 | 413; error: string }
> {
  const contentLength = req.headers.get("content-length");
  if (contentLength !== null) {
    const parsedLen = Number(contentLength);
    if (Number.isFinite(parsedLen) && parsedLen > maxBytes) {
      return {
        ok: false,
        status: 413,
        error: `Payload too large (max ${maxBytes} bytes).`,
      };
    }
  }

  const reader = req.body?.getReader();
  if (!reader) {
    return { ok: false, status: 400, error: "Invalid JSON request body." };
  }

  const chunks: Uint8Array[] = [];
  let totalBytes = 0;

  while (true) {
    const { done, value } = await reader.read();
    if (done) break;
    if (value) {
      totalBytes += value.byteLength;
      if (totalBytes > maxBytes) {
        try {
          await reader.cancel();
        } catch {
          // Ignore stream cancel error.
        }
        return {
          ok: false,
          status: 413,
          error: `Payload too large (max ${maxBytes} bytes).`,
        };
      }
      chunks.push(value);
    }
  }

  const merged = new Uint8Array(totalBytes);
  let offset = 0;
  for (const chunk of chunks) {
    merged.set(chunk, offset);
    offset += chunk.byteLength;
  }

  try {
    const text = new TextDecoder().decode(merged);
    return { ok: true, value: JSON.parse(text) };
  } catch {
    return { ok: false, status: 400, error: "Invalid JSON request body." };
  }
}

export interface HttpHandlerDeps {
  authEnv: AuthEnv;
  store: PushStore;
  firebaseEnv: {
    rawServiceAccountJson?: string | null;
    envProjectId?: string | null;
  };
  createTransport?: (credentials: ServiceAccountCredentials) => FcmTransport;
  maxBodyBytes?: number;
  staleAfterSeconds?: number;
  maxAttempts?: number;
  logger?: (message: string) => void;
}

export async function handlePushHttpRequest(
  req: Request,
  deps: HttpHandlerDeps,
): Promise<PushExecutionResult> {
  if (req.method !== "POST") {
    return {
      status: 405,
      body: { error: "Method not allowed. Use POST." },
    };
  }

  const auth = await authorizeRequest(req.headers, deps.authEnv, deps.store);
  if (!auth.authorized) {
    return {
      status: auth.status,
      body: { error: auth.error },
    };
  }

  const bodyResult = await readBoundedJsonBody(
    req,
    deps.maxBodyBytes ?? MAX_REQUEST_BODY_BYTES,
  );
  if (!bodyResult.ok) {
    return {
      status: bodyResult.status,
      body: { error: bodyResult.error },
    };
  }

  const parsed = parsePushRequest(bodyResult.value);
  if (!parsed.ok) {
    return {
      status: 400,
      body: { error: parsed.error },
    };
  }

  if (parsed.value.kind === "skip") {
    return {
      status: 200,
      body: {
        success: true,
        skipped: true,
        reason: parsed.value.reason,
      },
    };
  }

  const firebaseConfig = resolveFirebaseConfig(deps.firebaseEnv);
  const log = deps.logger ?? ((msg: string) => console.error(msg));

  const projectId = firebaseConfig.ok
    ? firebaseConfig.projectId
    : "unconfigured";

  const transport: FcmTransport = firebaseConfig.ok
    ? (deps.createTransport
      ? deps.createTransport(firebaseConfig.credentials)
      : new GoogleOAuthFcmTransport(firebaseConfig.credentials))
    : {
      sendToFid(): Promise<FcmSendResult> {
        return Promise.resolve({
          ok: false,
          status: 500,
          errorCode: firebaseConfig.errorCode,
        });
      },
    };

  try {
    const result = parsed.value.kind === "recover"
      ? await executeRecoverySweep({
        limit: parsed.value.limit,
        projectId,
        store: deps.store,
        fcm: transport,
        staleAfterSeconds: deps.staleAfterSeconds,
        maxAttempts: deps.maxAttempts,
      })
      : await executePushDispatch({
        request: parsed.value,
        projectId,
        store: deps.store,
        fcm: transport,
        staleAfterSeconds: deps.staleAfterSeconds,
        maxAttempts: deps.maxAttempts,
      });

    if (!firebaseConfig.ok && !result.body.skipped) {
      log(`Push config error: ${sanitizeForLog(firebaseConfig.safeReason)}`);
      return {
        status: 500,
        body: {
          error: "Push service configuration error.",
          ...(result.body.notification_id
            ? { notification_id: result.body.notification_id }
            : {}),
        },
      };
    }

    return result;
  } catch (err) {
    if (err instanceof NotificationStateError) {
      log(`Push DB state error: ${sanitizeForLog(err.message)}`);
      return {
        status: 500,
        body: { error: "Failed to persist notification push state." },
      };
    }

    log(
      `send-push-notification error: ${
        err instanceof Error ? sanitizeForLog(err.message) : "unknown error"
      }`,
    );
    return {
      status: 500,
      body: { error: "Internal server error." },
    };
  }
}
