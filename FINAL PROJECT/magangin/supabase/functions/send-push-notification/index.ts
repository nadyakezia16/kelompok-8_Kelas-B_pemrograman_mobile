import { createClient } from "@supabase/supabase-js";
import {
  GoogleOAuthFcmTransport,
  handlePushHttpRequest,
  sanitizeForLog,
  type ClaimNotificationOptions,
  type ClaimNotificationResult,
  type DeviceTokenRow,
  type FcmTransport,
  type NotificationRecord,
  type PushStore,
  type ServiceAccountCredentials,
} from "./lib.ts";

function jsonResponse(
  status: number,
  payload: Record<string, unknown>,
): Response {
  return new Response(JSON.stringify(payload), {
    status,
    headers: {
      "Content-Type": "application/json; charset=utf-8",
    },
  });
}

function createSupabasePushStore(
  supabaseUrl: string,
  serviceRoleKey: string,
): PushStore {
  const supabaseAdmin = createClient(supabaseUrl, serviceRoleKey, {
    auth: {
      autoRefreshToken: false,
      persistSession: false,
    },
  });

  return {
    async isAdminUser(jwt: string): Promise<boolean> {
      const { data: userData, error: userError } = await supabaseAdmin.auth
        .getUser(jwt);

      if (userError || !userData?.user) {
        throw new Error("Invalid user token");
      }

      const { data: profile, error: profileError } = await supabaseAdmin
        .from("profiles")
        .select("role")
        .eq("id", userData.user.id)
        .maybeSingle();

      if (profileError) {
        throw new Error("Failed to verify user role");
      }

      return profile?.role === "admin";
    },

    async getNotificationById(id: string): Promise<NotificationRecord | null> {
      const { data, error } = await supabaseAdmin
        .from("notifications")
        .select(
          "id, user_id, title, body, application_id, is_read, push_status, push_attempted_at, push_retry_count",
        )
        .eq("id", id)
        .maybeSingle();

      if (error) {
        throw new Error(`Query notification failed (${error.code ?? "DB_ERR"})`);
      }

      return data as NotificationRecord | null;
    },

    async insertNotification(input: {
      user_id: string;
      title: string;
      body: string;
      application_id: string | null;
      push_status: string;
      push_retry_count: number;
      push_attempted_at: string;
    }): Promise<NotificationRecord> {
      const { data, error } = await supabaseAdmin
        .from("notifications")
        .insert({
          user_id: input.user_id,
          title: input.title,
          body: input.body,
          application_id: input.application_id,
          push_status: input.push_status,
          push_retry_count: input.push_retry_count,
          push_attempted_at: input.push_attempted_at,
        })
        .select(
          "id, user_id, title, body, application_id, is_read, push_status, push_retry_count",
        )
        .single();

      if (error || !data) {
        throw new Error(
          `Insert notification failed (${error?.code ?? "DB_ERR"})`,
        );
      }

      return data as NotificationRecord;
    },

    async claimNotificationForPush(
      id: string,
      options: ClaimNotificationOptions,
    ): Promise<ClaimNotificationResult> {
      const { data, error } = await supabaseAdmin.rpc(
        "claim_notification_for_push",
        {
          p_notification_id: id,
          p_stale_after_seconds: options.staleAfterSeconds,
          p_max_attempts: options.maxAttempts,
          p_allow_failed_retry: options.allowFailedRetry,
        },
      );

      if (error) {
        throw new Error(
          `Atomic notification claim failed (${error.code ?? "DB_ERR"})`,
        );
      }

      if (Array.isArray(data) && data.length > 0) {
        return {
          claimed: true,
          record: data[0] as NotificationRecord,
        };
      }

      const existing = await this.getNotificationById(id);
      if (!existing) {
        return { claimed: false, reason: "not_found" };
      }

      if ((existing.push_retry_count ?? 0) >= options.maxAttempts) {
        return { claimed: false, reason: "max_retries_exceeded" };
      }

      if (existing.push_status === "processing") {
        return { claimed: false, reason: "in_progress" };
      }

      return { claimed: false, reason: "already_processed" };
    },

    async findRecoverableNotifications(
      limit: number,
      staleAfterSeconds: number,
      maxAttempts: number,
    ): Promise<NotificationRecord[]> {
      const staleCutoffIso = new Date(
        Date.now() - staleAfterSeconds * 1000,
      ).toISOString();
      const pendingCutoffIso = new Date(Date.now() - 60_000).toISOString();

      const { data, error } = await supabaseAdmin
        .from("notifications")
        .select(
          "id, user_id, title, body, application_id, is_read, push_status, push_attempted_at, push_retry_count",
        )
        .lt("push_retry_count", maxAttempts)
        .or(
          `and(push_status.eq.processing,or(push_attempted_at.is.null,push_attempted_at.lt.${staleCutoffIso})),and(push_status.eq.pending,created_at.lt.${pendingCutoffIso})`,
        )
        .order("created_at", { ascending: true })
        .limit(limit);

      if (error) {
        throw new Error(
          `Query recoverable notifications failed (${error.code ?? "DB_ERR"})`,
        );
      }

      return (data ?? []) as NotificationRecord[];
    },

    async updateNotificationPushState(
      id: string,
      state: {
        push_status: "sent" | "partial" | "failed" | "no_device";
        push_error: string | null;
        push_attempted_at: string;
        push_sent_at: string | null;
      },
    ): Promise<void> {
      const { error } = await supabaseAdmin
        .from("notifications")
        .update(state)
        .eq("id", id);

      if (error) {
        throw new Error(
          `Update notification state failed (${error.code ?? "DB_ERR"})`,
        );
      }
    },

    async getDeviceTokensByUserId(userId: string): Promise<DeviceTokenRow[]> {
      const { data, error } = await supabaseAdmin
        .from("device_tokens")
        .select("id, installation_id, platform, updated_at")
        .eq("user_id", userId)
        .order("updated_at", { ascending: false });

      if (error) {
        throw new Error(
          `Query device_tokens failed (${error.code ?? "DB_ERR"})`,
        );
      }

      return (data ?? []) as DeviceTokenRow[];
    },

    async deleteDeviceToken(
      userId: string,
      installationId: string,
    ): Promise<void> {
      const { error } = await supabaseAdmin
        .from("device_tokens")
        .delete()
        .eq("user_id", userId)
        .eq("installation_id", installationId);

      if (error) {
        throw new Error(
          `Delete stale device_token failed (${error.code ?? "DB_ERR"})`,
        );
      }
    },
  };
}

let cachedCredSignature: string | null = null;
let cachedTransport: FcmTransport | null = null;

function getCachedFcmTransport(
  credentials: ServiceAccountCredentials,
): FcmTransport {
  const signature =
    `${credentials.project_id}:${credentials.client_email}:${credentials.private_key.length}`;
  if (cachedTransport && cachedCredSignature === signature) {
    return cachedTransport;
  }

  cachedTransport = new GoogleOAuthFcmTransport(credentials);
  cachedCredSignature = signature;
  return cachedTransport;
}

Deno.serve(async (req: Request): Promise<Response> => {
  const supabaseUrl = Deno.env.get("SUPABASE_URL")?.trim() ?? "";
  const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")?.trim() ??
    "";
  const webhookSecret = Deno.env.get("PUSH_WEBHOOK_SECRET")?.trim() ?? "";

  if (!supabaseUrl || !serviceRoleKey) {
    console.error("Server misconfiguration: missing Supabase runtime env vars.");
    return jsonResponse(500, { error: "Internal server error." });
  }

  const store = createSupabasePushStore(supabaseUrl, serviceRoleKey);

  const result = await handlePushHttpRequest(req, {
    authEnv: {
      webhookSecret,
      serviceRoleKey,
    },
    store,
    firebaseEnv: {
      rawServiceAccountJson: Deno.env.get("FIREBASE_SERVICE_ACCOUNT_JSON"),
      envProjectId: Deno.env.get("FIREBASE_PROJECT_ID"),
    },
    createTransport: getCachedFcmTransport,
    logger: (message: string) => console.error(sanitizeForLog(message)),
  });

  return jsonResponse(result.status, result.body);
});
