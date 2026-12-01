import test from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { resolve } from "node:path";
import {
  authorizeRequest,
  buildFcmFidPayload,
  constantTimeEqual,
  createGoogleJwtAssertion,
  GoogleOAuthFcmTransport,
  handlePushHttpRequest,
  MAX_REQUEST_BODY_BYTES,
  parsePushRequest,
  parseServiceAccountJson,
  resolveFirebaseConfig,
  sanitizeForLog,
  type ClaimNotificationOptions,
  type ClaimNotificationResult,
  type DeviceTokenRow,
  type FcmSendResult,
  type FcmTransport,
  type NotificationRecord,
  type PushStore,
} from "./lib.ts";

/**
 * In-memory test double for PushStore.
 * Note: JavaScript's single-threaded event loop simulates atomic check-and-set
 * for unit tests, but does NOT prove PostgreSQL row-level locking under multi-worker
 * concurrency; real atomicity of claim_notification_for_push() requires integration
 * testing against a Supabase staging database.
 */
class InMemoryPushStore implements PushStore {
  notifications = new Map<string, NotificationRecord>();
  deviceTokens: Array<{ user_id: string } & DeviceTokenRow> = [];
  adminTokens = new Set<string>();
  validStudentTokens = new Set<string>();
  deletedTokens: Array<{ userId: string; installationId: string }> = [];
  failOnClaim = false;
  failOnUpdateState = false;
  private seq = 1;

  async isAdminUser(jwt: string): Promise<boolean> {
    if (this.adminTokens.has(jwt)) return true;
    if (this.validStudentTokens.has(jwt)) return false;
    throw new Error("Invalid JWT");
  }

  async getNotificationById(id: string): Promise<NotificationRecord | null> {
    return this.notifications.get(id) ?? null;
  }

  async insertNotification(input: {
    user_id: string;
    title: string;
    body: string;
    application_id: string | null;
    push_status: string;
    push_retry_count: number;
    push_attempted_at: string;
  }): Promise<NotificationRecord> {
    const id = `00000000-0000-4000-8000-${String(this.seq++).padStart(12, "0")}`;
    const record: NotificationRecord = {
      id,
      user_id: input.user_id,
      title: input.title,
      body: input.body,
      application_id: input.application_id,
      is_read: false,
      push_status: input.push_status,
      push_retry_count: input.push_retry_count,
      push_attempted_at: input.push_attempted_at,
      push_error: null,
      push_sent_at: null,
    };
    this.notifications.set(id, record);
    return record;
  }

  async claimNotificationForPush(
    id: string,
    options: ClaimNotificationOptions,
  ): Promise<ClaimNotificationResult> {
    if (this.failOnClaim) {
      throw new Error("Simulated DB error: column push_status missing (42703)");
    }

    const existing = this.notifications.get(id);
    if (!existing) {
      return { claimed: false, reason: "not_found" };
    }

    const retries = existing.push_retry_count ?? 0;
    if (retries >= options.maxAttempts) {
      return { claimed: false, reason: "max_retries_exceeded" };
    }

    const staleCutoffMs = Date.now() - options.staleAfterSeconds * 1000;
    const attemptedMs = existing.push_attempted_at
      ? Date.parse(existing.push_attempted_at)
      : NaN;
    const isStaleProcessing = existing.push_status === "processing" &&
      (Number.isNaN(attemptedMs) || attemptedMs < staleCutoffMs);

    const canClaim = existing.push_status === "pending" ||
      isStaleProcessing ||
      (options.allowFailedRetry && existing.push_status === "failed");

    if (!canClaim) {
      return {
        claimed: false,
        reason: existing.push_status === "processing"
          ? "in_progress"
          : "already_processed",
      };
    }

    existing.push_status = "processing";
    existing.push_attempted_at = new Date().toISOString();
    existing.push_retry_count = retries + 1;
    return { claimed: true, record: { ...existing } };
  }

  async findRecoverableNotifications(
    limit: number,
    staleAfterSeconds: number,
    maxAttempts: number,
  ): Promise<NotificationRecord[]> {
    const staleCutoffMs = Date.now() - staleAfterSeconds * 1000;
    const matches: NotificationRecord[] = [];
    for (const row of this.notifications.values()) {
      if ((row.push_retry_count ?? 0) >= maxAttempts) continue;
      if (row.push_status === "processing") {
        const attemptedMs = row.push_attempted_at
          ? Date.parse(row.push_attempted_at)
          : NaN;
        if (Number.isNaN(attemptedMs) || attemptedMs < staleCutoffMs) {
          matches.push({ ...row });
        }
      }
      if (matches.length >= limit) break;
    }
    return matches;
  }

  async updateNotificationPushState(
    id: string,
    state: {
      push_status: "sent" | "partial" | "failed" | "no_device";
      push_error: string | null;
      push_attempted_at: string;
      push_sent_at: string | null;
    },
  ): Promise<void> {
    if (this.failOnUpdateState) {
      throw new Error("Simulated DB failure updating push_status");
    }
    const existing = this.notifications.get(id);
    if (!existing) return;
    existing.push_status = state.push_status;
    existing.push_error = state.push_error;
    existing.push_attempted_at = state.push_attempted_at;
    existing.push_sent_at = state.push_sent_at;
  }

  async getDeviceTokensByUserId(userId: string): Promise<DeviceTokenRow[]> {
    return this.deviceTokens.filter((row) => row.user_id === userId);
  }

  async deleteDeviceToken(userId: string, installationId: string): Promise<void> {
    this.deletedTokens.push({ userId, installationId });
    this.deviceTokens = this.deviceTokens.filter(
      (row) => !(row.user_id === userId && row.installation_id === installationId),
    );
  }
}

const STUDENT_ID = "11111111-1111-4111-8111-111111111111";
const APPLICATION_ID = "22222222-2222-4222-8222-222222222222";
const NOTIFICATION_ID = "33333333-3333-4333-8333-333333333333";
const WEBHOOK_SECRET = "super-secret-webhook-value-32chars";
const SERVICE_ROLE_SECRET = "super-secret-service-role-key";
const TEST_PROJECT_ID = "magangin-43241";

function buildValidFirebaseEnv() {
  return {
    envProjectId: TEST_PROJECT_ID,
    rawServiceAccountJson: JSON.stringify({
      project_id: TEST_PROJECT_ID,
      client_email: "firebase-adminsdk@magangin-43241.iam.gserviceaccount.com",
      private_key: "-----BEGIN PRIVATE KEY-----\nTESTKEYDATA\n-----END PRIVATE KEY-----",
    }),
  };
}

function makeWebhookRequest(body: unknown, headers: Record<string, string> = {}) {
  return new Request("https://example.supabase.co/functions/v1/send-push-notification", {
    method: "POST",
    headers: {
      "Content-Type": "application/json",
      "x-webhook-secret": WEBHOOK_SECRET,
      ...headers,
    },
    body: JSON.stringify(body),
  });
}

test("constantTimeEqual and sanitizeForLog guard secrets", () => {
  assert.equal(constantTimeEqual("secret-abc", "secret-abc"), true);
  assert.equal(constantTimeEqual("secret-abc", "secret-abd"), false);
  assert.equal(constantTimeEqual("secret-abc", "secret-abcd"), false);

  const sanitized = sanitizeForLog(
    "Error Bearer my-secret-token and eyJhbGciOiJIUzI1NiJ9.eyJzdWIiOiIxIn0.sig",
  );
  assert.equal(sanitized.includes("my-secret-token"), false);
  assert.equal(sanitized.includes("eyJhbGciOiJIUzI1NiJ9"), false);
});

test("authorizeRequest rejects student JWT with 403 and prevents direct dispatch", async () => {
  const store = new InMemoryPushStore();
  store.adminTokens.add("admin-jwt");
  store.validStudentTokens.add("student-jwt");
  let fcmCalled = false;

  const req = new Request("https://example.supabase.co/functions/v1/send-push-notification", {
    method: "POST",
    headers: {
      "Content-Type": "application/json",
      Authorization: "Bearer student-jwt",
    },
    body: JSON.stringify({
      user_id: STUDENT_ID,
      title: "Fake Accepted",
      body: "Spoofed notification",
    }),
  });

  const res = await handlePushHttpRequest(req, {
    authEnv: { webhookSecret: WEBHOOK_SECRET, serviceRoleKey: SERVICE_ROLE_SECRET },
    store,
    firebaseEnv: buildValidFirebaseEnv(),
    createTransport: () => ({
      async sendToFid() {
        fcmCalled = true;
        return { ok: true, status: 200 };
      },
    }),
  });

  assert.equal(res.status, 403);
  assert.equal(store.notifications.size, 0);
  assert.equal(fcmCalled, false);

  const invalidWebhook = await authorizeRequest(
    new Headers({ "x-webhook-secret": "wrong" }),
    { webhookSecret: WEBHOOK_SECRET, serviceRoleKey: SERVICE_ROLE_SECRET },
    store,
  );
  assert.equal(invalidWebhook.authorized, false);
  if (!invalidWebhook.authorized) assert.equal(invalidWebhook.status, 401);
});

test("two identical concurrent webhooks only send push once (atomic claim prevents duplicate)", async () => {
  const store = new InMemoryPushStore();
  store.notifications.set(NOTIFICATION_ID, {
    id: NOTIFICATION_ID,
    user_id: STUDENT_ID,
    title: "Lamaran diterima!",
    body: "Selamat! Lamaran kamu diterima.",
    application_id: APPLICATION_ID,
    push_status: "pending",
    push_retry_count: 0,
  });
  store.deviceTokens.push({
    user_id: STUDENT_ID,
    installation_id: "fid-student-device-1",
    platform: "android",
  });

  let fcmSendCount = 0;
  const fcm: FcmTransport = {
    async sendToFid() {
      fcmSendCount++;
      await new Promise((resolveDelay) => setTimeout(resolveDelay, 20));
      return { ok: true, status: 200, messageName: "projects/magangin-43241/messages/1" };
    },
  };

  const webhookPayload = {
    type: "INSERT",
    table: "notifications",
    schema: "public",
    record: {
      id: NOTIFICATION_ID,
      user_id: STUDENT_ID,
      title: "Lamaran diterima!",
      body: "Selamat! Lamaran kamu diterima.",
      application_id: APPLICATION_ID,
    },
  };

  const [res1, res2] = await Promise.all([
    handlePushHttpRequest(makeWebhookRequest(webhookPayload), {
      authEnv: { webhookSecret: WEBHOOK_SECRET, serviceRoleKey: SERVICE_ROLE_SECRET },
      store,
      firebaseEnv: buildValidFirebaseEnv(),
      createTransport: () => fcm,
    }),
    handlePushHttpRequest(makeWebhookRequest(webhookPayload), {
      authEnv: { webhookSecret: WEBHOOK_SECRET, serviceRoleKey: SERVICE_ROLE_SECRET },
      store,
      firebaseEnv: buildValidFirebaseEnv(),
      createTransport: () => fcm,
    }),
  ]);

  assert.equal(res1.status, 200);
  assert.equal(res2.status, 200);
  assert.equal(fcmSendCount, 1);

  const skippedCount = [res1, res2].filter((r) => r.body.skipped === true).length;
  const sentCount = [res1, res2].filter((r) => r.body.push_status === "sent").length;
  assert.equal(skippedCount, 1);
  assert.equal(sentCount, 1);
  assert.equal(store.notifications.get(NOTIFICATION_ID)?.push_retry_count, 1);
});

test("recovers stuck processing notification and enforces max retry limit", async () => {
  const store = new InMemoryPushStore();
  const tenMinutesAgo = new Date(Date.now() - 10 * 60 * 1000).toISOString();
  store.notifications.set(NOTIFICATION_ID, {
    id: NOTIFICATION_ID,
    user_id: STUDENT_ID,
    title: "Undangan wawancara",
    body: "Kamu masuk tahap wawancara.",
    application_id: APPLICATION_ID,
    push_status: "processing",
    push_attempted_at: tenMinutesAgo,
    push_retry_count: 1,
  });
  store.deviceTokens.push({
    user_id: STUDENT_ID,
    installation_id: "fid-student-device-1",
    platform: "android",
  });

  let fcmSendCount = 0;
  const recoveryRes = await handlePushHttpRequest(
    makeWebhookRequest({ action: "recover", limit: 10 }),
    {
      authEnv: { webhookSecret: WEBHOOK_SECRET, serviceRoleKey: SERVICE_ROLE_SECRET },
      store,
      firebaseEnv: buildValidFirebaseEnv(),
      staleAfterSeconds: 300,
      maxAttempts: 3,
      createTransport: () => ({
        async sendToFid() {
          fcmSendCount++;
          return { ok: true, status: 200, messageName: "msg-recovered" };
        },
      }),
    },
  );

  assert.equal(recoveryRes.status, 200);
  assert.equal(recoveryRes.body.recovered_candidates, 1);
  assert.equal(fcmSendCount, 1);
  assert.equal(store.notifications.get(NOTIFICATION_ID)?.push_status, "sent");
  assert.equal(store.notifications.get(NOTIFICATION_ID)?.push_retry_count, 2);

  // Notification that already reached max_attempts=3 must not be retried again
  const exhaustedId = "44444444-4444-4444-8444-444444444444";
  store.notifications.set(exhaustedId, {
    id: exhaustedId,
    user_id: STUDENT_ID,
    title: "Retry exhausted",
    body: "Body",
    push_status: "failed",
    push_retry_count: 3,
  });

  const retryExhaustedRes = await handlePushHttpRequest(
    makeWebhookRequest({
      user_id: STUDENT_ID,
      notification_id: exhaustedId,
      title: "Retry exhausted",
      body: "Body",
      retry: true,
    }),
    {
      authEnv: { webhookSecret: WEBHOOK_SECRET, serviceRoleKey: SERVICE_ROLE_SECRET },
      store,
      firebaseEnv: buildValidFirebaseEnv(),
      maxAttempts: 3,
      createTransport: () => ({
        async sendToFid() {
          fcmSendCount++;
          return { ok: true, status: 200 };
        },
      }),
    },
  );

  assert.equal(retryExhaustedRes.status, 200);
  assert.equal(retryExhaustedRes.body.skipped, true);
  assert.equal(retryExhaustedRes.body.reason, "max_retries_exceeded");
  assert.equal(fcmSendCount, 1);
});

test("fails loudly with sanitized 500 when atomic claim or DB state update fails", async () => {
  const store = new InMemoryPushStore();
  store.notifications.set(NOTIFICATION_ID, {
    id: NOTIFICATION_ID,
    user_id: STUDENT_ID,
    title: "Status lamaran",
    body: "Lamaran diproses.",
    push_status: "pending",
    push_retry_count: 0,
  });
  store.deviceTokens.push({
    user_id: STUDENT_ID,
    installation_id: "fid-device-1",
    platform: "android",
  });

  // 1. Claim failure -> no push sent, 500 without leaking DB error details
  store.failOnClaim = true;
  let fcmCalled = false;
  const logged: string[] = [];
  const claimFailRes = await handlePushHttpRequest(
    makeWebhookRequest({
      type: "INSERT",
      table: "notifications",
      record: {
        id: NOTIFICATION_ID,
        user_id: STUDENT_ID,
        title: "Status lamaran",
        body: "Lamaran diproses.",
      },
    }),
    {
      authEnv: { webhookSecret: WEBHOOK_SECRET, serviceRoleKey: SERVICE_ROLE_SECRET },
      store,
      firebaseEnv: buildValidFirebaseEnv(),
      createTransport: () => ({
        async sendToFid() {
          fcmCalled = true;
          return { ok: true, status: 200 };
        },
      }),
      logger: (msg) => logged.push(msg),
    },
  );

  assert.equal(claimFailRes.status, 500);
  assert.equal(claimFailRes.body.error, "Internal server error.");
  assert.equal(JSON.stringify(claimFailRes.body).includes("42703"), false);
  assert.equal(fcmCalled, false);

  // 2. DB push_status update failure -> returns 500, does NOT pretend 200 OK
  store.failOnClaim = false;
  store.failOnUpdateState = true;
  const updateFailRes = await handlePushHttpRequest(
    makeWebhookRequest({
      type: "INSERT",
      table: "notifications",
      record: {
        id: NOTIFICATION_ID,
        user_id: STUDENT_ID,
        title: "Status lamaran",
        body: "Lamaran diproses.",
      },
    }),
    {
      authEnv: { webhookSecret: WEBHOOK_SECRET, serviceRoleKey: SERVICE_ROLE_SECRET },
      store,
      firebaseEnv: buildValidFirebaseEnv(),
      createTransport: () => ({
        async sendToFid() {
          return { ok: true, status: 200 };
        },
      }),
      logger: (msg) => logged.push(msg),
    },
  );

  assert.equal(updateFailRes.status, 500);
  assert.equal(updateFailRes.body.error, "Failed to persist notification push state.");
  assert.equal(JSON.stringify(updateFailRes.body).includes("Simulated DB"), false);
  assert.ok(logged.length >= 2);
});

test("invalid Firebase credentials still persist notification and do not leak secrets in error response", async () => {
  const store = new InMemoryPushStore();
  store.deviceTokens.push({
    user_id: STUDENT_ID,
    installation_id: "fid-device-1",
    platform: "android",
  });

  const logs: string[] = [];
  const res = await handlePushHttpRequest(
    makeWebhookRequest({
      user_id: STUDENT_ID,
      title: "Akun diverifikasi",
      body: "Akun mahasiswa kamu telah diverifikasi.",
    }),
    {
      authEnv: { webhookSecret: WEBHOOK_SECRET, serviceRoleKey: SERVICE_ROLE_SECRET },
      store,
      firebaseEnv: {
        envProjectId: TEST_PROJECT_ID,
        rawServiceAccountJson: JSON.stringify({
          project_id: "wrong-project-id",
          client_email: "secret-sa@wrong-project.iam.gserviceaccount.com",
          private_key: "-----BEGIN PRIVATE KEY-----\nSECRET_KEY_MATERIAL\n-----END PRIVATE KEY-----",
        }),
      },
      logger: (m) => logs.push(m),
    },
  );

  assert.equal(res.status, 500);
  assert.equal(res.body.error, "Push service configuration error.");
  const serialized = JSON.stringify(res.body);
  assert.equal(serialized.includes("SECRET_KEY_MATERIAL"), false);
  assert.equal(serialized.includes("secret-sa@"), false);
  assert.equal(serialized.includes(WEBHOOK_SECRET), false);
  assert.equal(serialized.includes(SERVICE_ROLE_SECRET), false);

  // Notification record must STILL be saved in DB!
  assert.equal(store.notifications.size, 1);
  const saved = Array.from(store.notifications.values())[0];
  assert.equal(saved.push_status, "failed");
  assert.match(saved.push_error ?? "", /FCM_CONFIG_ERROR/);

  // Missing FIREBASE_PROJECT_ID must fail config check (no hardcoded fallback)
  const missingProject = resolveFirebaseConfig({
    envProjectId: "",
    rawServiceAccountJson: buildValidFirebaseEnv().rawServiceAccountJson,
  });
  assert.equal(missingProject.ok, false);
});

test("enforces request body size limit (413) and strict payload validation (400)", async () => {
  const store = new InMemoryPushStore();
  const oversizedBody = JSON.stringify({
    user_id: STUDENT_ID,
    title: "Test",
    body: "x".repeat(MAX_REQUEST_BODY_BYTES + 500),
  });

  const req = new Request("https://example.supabase.co/functions/v1/send-push-notification", {
    method: "POST",
    headers: {
      "Content-Type": "application/json",
      "x-webhook-secret": WEBHOOK_SECRET,
    },
    body: oversizedBody,
  });

  const res = await handlePushHttpRequest(req, {
    authEnv: { webhookSecret: WEBHOOK_SECRET, serviceRoleKey: SERVICE_ROLE_SECRET },
    store,
    firebaseEnv: buildValidFirebaseEnv(),
  });
  assert.equal(res.status, 413);

  const reservedKeyParse = parsePushRequest({
    user_id: STUDENT_ID,
    title: "Ok",
    body: "Ok",
    data: { "google.c.sender.id": "forbidden" },
  });
  assert.equal(reservedKeyParse.ok, false);
});

test("multi-device partial delivery, network timeout keeps FID, and UNREGISTERED removes only stale FID", async () => {
  const store = new InMemoryPushStore();
  store.notifications.set(NOTIFICATION_ID, {
    id: NOTIFICATION_ID,
    user_id: STUDENT_ID,
    title: "Lamaran sedang diproses",
    body: "Perusahaan sedang meninjau lamaranmu.",
    application_id: APPLICATION_ID,
    push_status: "pending",
    push_retry_count: 0,
  });

  store.deviceTokens.push(
    { user_id: STUDENT_ID, installation_id: "fid-ok-1", platform: "android" },
    { user_id: STUDENT_ID, installation_id: "fid-timeout-2", platform: "android" },
    { user_id: STUDENT_ID, installation_id: "fid-timeout-2", platform: "android" }, // duplicate
    { user_id: STUDENT_ID, installation_id: "fid-unreg-3", platform: "ios" },
  );

  const res = await handlePushHttpRequest(
    makeWebhookRequest({
      type: "INSERT",
      table: "notifications",
      record: {
        id: NOTIFICATION_ID,
        user_id: STUDENT_ID,
        title: "Lamaran sedang diproses",
        body: "Perusahaan sedang meninjau lamaranmu.",
        application_id: APPLICATION_ID,
      },
    }),
    {
      authEnv: { webhookSecret: WEBHOOK_SECRET, serviceRoleKey: SERVICE_ROLE_SECRET },
      store,
      firebaseEnv: buildValidFirebaseEnv(),
      createTransport: () => ({
        async sendToFid({ fid }): Promise<FcmSendResult> {
          if (fid === "fid-ok-1") {
            return { ok: true, status: 200, messageName: "msg-1" };
          }
          if (fid === "fid-timeout-2") {
            throw new Error("ETIMEDOUT");
          }
          return { ok: false, status: 404, errorCode: "UNREGISTERED" };
        },
      }),
    },
  );

  assert.equal(res.status, 200);
  assert.equal(res.body.total_devices, 3);
  assert.equal(res.body.delivered, 1);
  assert.equal(res.body.failed, 2);
  assert.equal(res.body.cleaned_tokens, 1);
  assert.equal(res.body.push_status, "partial");

  // Only fid-unreg-3 was removed; fid-ok-1 and fid-timeout-2 remain!
  assert.deepEqual(store.deletedTokens, [
    { userId: STUDENT_ID, installationId: "fid-unreg-3" },
  ]);
  assert.deepEqual(
    store.deviceTokens.map((t) => t.installation_id).sort(),
    ["fid-ok-1", "fid-timeout-2", "fid-timeout-2"],
  );
  assert.equal(store.notifications.get(NOTIFICATION_ID)?.push_status, "partial");
});

test("UPDATE is_read on notifications is ignored and does not resend push", async () => {
  const store = new InMemoryPushStore();
  let fcmCalled = false;

  const res = await handlePushHttpRequest(
    makeWebhookRequest({
      type: "UPDATE",
      table: "notifications",
      schema: "public",
      record: {
        id: NOTIFICATION_ID,
        user_id: STUDENT_ID,
        title: "Lamaran diterima!",
        body: "Selamat!",
        is_read: true,
      },
      old_record: {
        id: NOTIFICATION_ID,
        is_read: false,
      },
    }),
    {
      authEnv: { webhookSecret: WEBHOOK_SECRET, serviceRoleKey: SERVICE_ROLE_SECRET },
      store,
      firebaseEnv: buildValidFirebaseEnv(),
      createTransport: () => ({
        async sendToFid() {
          fcmCalled = true;
          return { ok: true, status: 200 };
        },
      }),
    },
  );

  assert.equal(res.status, 200);
  assert.equal(res.body.skipped, true);
  assert.equal(fcmCalled, false);
});

test("migration SQL preserves existing application triggers and dispatches only on notification INSERT", () => {
  const sql = readFileSync(
    resolve(process.cwd(), "supabase/migrations/20261201_push_notifications_backend.sql"),
    "utf8",
  );

  // Must not create duplicate application triggers or drop existing ones
  assert.equal(/CREATE\s+TRIGGER\s+.*\s+ON\s+public\.applications/i.test(sql), false);
  assert.equal(/DROP\s+TRIGGER\s+.*\s+on_application_/i.test(sql), false);
  assert.equal(/DROP\s+TRIGGER\s+.*\s+prevent_student_document_verification_changes/i.test(sql), false);

  // Dispatch trigger fires only AFTER INSERT WHEN push_status = 'pending'
  assert.match(
    sql,
    /CREATE\s+TRIGGER\s+trg_notifications_dispatch_push\s+AFTER\s+INSERT\s+ON\s+public\.notifications\s+FOR\s+EACH\s+ROW\s+WHEN\s*\(\s*NEW\.push_status\s*=\s*'pending'\s*\)/i,
  );

  // pg_net schema & net.http_post search_path consistency
  assert.match(sql, /CREATE\s+EXTENSION\s+IF\s+NOT\s+EXISTS\s+pg_net\s+WITH\s+SCHEMA\s+extensions/i);
  assert.match(sql, /SET\s+search_path\s*=\s*public,\s*net,\s*extensions/i);
});

test("GoogleOAuthFcmTransport signs JWT, caches OAuth2 token, and sends FCM v1 message.fid", async () => {
  const keyPair = await crypto.subtle.generateKey(
    {
      name: "RSASSA-PKCS1-v1_5",
      modulusLength: 2048,
      publicExponent: new Uint8Array([1, 0, 1]),
      hash: "SHA-256",
    },
    true,
    ["sign", "verify"],
  );
  const pkcs8 = await crypto.subtle.exportKey("pkcs8", keyPair.privateKey);
  const b64 = btoa(String.fromCharCode(...new Uint8Array(pkcs8)));
  const pem = `-----BEGIN PRIVATE KEY-----\n${b64}\n-----END PRIVATE KEY-----`;

  const rawServiceAccount = JSON.stringify({
    project_id: TEST_PROJECT_ID,
    client_email: "firebase-adminsdk@magangin-43241.iam.gserviceaccount.com",
    private_key: pem,
  });

  const creds = parseServiceAccountJson(rawServiceAccount);
  const assertion = await createGoogleJwtAssertion(creds, 1_700_000_000);
  assert.equal(assertion.split(".").length, 3);

  const fidPayload = buildFcmFidPayload({
    fid: "fid-real-1",
    title: "Judul",
    body: "Isi",
    data: { application_id: APPLICATION_ID },
  });
  assert.equal("token" in (fidPayload.message as Record<string, unknown>), false);
  assert.equal((fidPayload.message as Record<string, unknown>).fid, "fid-real-1");

  let oauthCalls = 0;
  let fcmCalls = 0;
  let capturedFcmBody: Record<string, unknown> | null = null;
  let capturedFcmUrl = "";

  const mockFetch: typeof fetch = async (input, init) => {
    const url = String(input);
    if (url === "https://oauth2.googleapis.com/token") {
      oauthCalls++;
      return new Response(
        JSON.stringify({ access_token: "oauth-access-token-123", expires_in: 3600 }),
        { status: 200, headers: { "Content-Type": "application/json" } },
      );
    }

    fcmCalls++;
    capturedFcmUrl = url;
    capturedFcmBody = JSON.parse(String(init?.body)) as Record<string, unknown>;
    return new Response(
      JSON.stringify({ name: "projects/magangin-43241/messages/msg-1" }),
      { status: 200, headers: { "Content-Type": "application/json" } },
    );
  };

  const transport = new GoogleOAuthFcmTransport(creds, mockFetch);
  const res1 = await transport.sendToFid({
    projectId: TEST_PROJECT_ID,
    fid: "fid-real-1",
    title: "Judul 1",
    body: "Isi 1",
    data: { application_id: APPLICATION_ID },
  });
  const res2 = await transport.sendToFid({
    projectId: TEST_PROJECT_ID,
    fid: "fid-real-2",
    title: "Judul 2",
    body: "Isi 2",
    data: {},
  });

  assert.equal(res1.ok, true);
  assert.equal(res2.ok, true);
  assert.equal(oauthCalls, 1);
  assert.equal(fcmCalls, 2);
  assert.equal(
    capturedFcmUrl,
    "https://fcm.googleapis.com/v1/projects/magangin-43241/messages:send",
  );
  assert.equal((capturedFcmBody?.message as Record<string, unknown>)?.fid, "fid-real-2");
});
