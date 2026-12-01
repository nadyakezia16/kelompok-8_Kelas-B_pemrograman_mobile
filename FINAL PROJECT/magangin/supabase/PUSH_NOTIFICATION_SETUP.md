# Setup, Deployment & Testing Push Notification Backend (Magangin)

Dokumen ini menjelaskan arsitektur, urutan konfigurasi secrets, deployment, recovery, dan pengujian backend push notification otomatis untuk **Magangin** (`com.magangin.magangin`) menggunakan **Supabase Edge Functions**, **PostgreSQL Triggers (`pg_net` + Vault)**, dan **Firebase Cloud Messaging (FCM) HTTP v1 API**.

---

## 1. Ringkasan Arsitektur & Kompatibilitas FID

Aplikasi Flutter Magangin memakai `firebase_messaging: ^17.1.0` dengan mode **Firebase Installation ID (FID)** (`firebase_messaging_installation_id_enabled = true` di `AndroidManifest.xml`, `FirebaseMessaging.instance.register()`, dan stream `onRegistered`) dan menyimpan `installation_id` ke tabel `public.device_tokens`.

Edge Function [`send-push-notification`](functions/send-push-notification/index.ts) menggunakan **FCM HTTP v1 API resmi**:

- Endpoint: `POST https://fcm.googleapis.com/v1/projects/<FIREBASE_PROJECT_ID>/messages:send`
- Target field resmi untuk FID: `message.fid`
- Autentikasi server-to-server: Google OAuth 2.0 Service Account (`RS256` JWT assertion) dengan scope `https://www.googleapis.com/auth/firebase.messaging`
- Konfigurasi environment: `FIREBASE_PROJECT_ID` wajib disetel dan divalidasi cocok dengan `project_id` di dalam `FIREBASE_SERVICE_ACCOUNT_JSON` (tanpa fallback hardcoded).

### Integrasi dengan Trigger Existing & `pg_net`
- Database remote sudah memiliki trigger lamaran existing:
  - `on_application_created_notification`
  - `on_application_status_changed_notification`
  - serta trigger proteksi verifikasi dokumen `prevent_student_document_verification_changes`.
- **Pertahankan seluruh trigger existing tersebut.** Migrasi [20261201_push_notifications_backend.sql](migrations/20261201_push_notifications_backend.sql) tidak membuat trigger aplikasi duplikat dan hanya menambahkan:
  - Trigger verifikasi profil mahasiswa (`trg_profiles_student_verification_notification`)
  - Trigger verifikasi dokumen mahasiswa (`trg_documents_student_verification_notification`, berjalan `AFTER UPDATE OF verification_status` sehingga tidak mengganggu `prevent_student_document_verification_changes`)
  - Trigger dispatch push (`trg_notifications_dispatch_push`, berjalan `AFTER INSERT` pada `public.notifications` ketika `NEW.push_status = 'pending'`)
- **Schema `pg_net`**: extension dipasang dengan `CREATE EXTENSION IF NOT EXISTS pg_net WITH SCHEMA extensions;`. Di Supabase/PostgreSQL, `pg_net` menyimpan tabel antrean dan fungsinya di namespace internal **`net`** (`net.http_post`, `net.http_request_queue`, `net._http_response`). Fungsi trigger `handle_notification_push_dispatch()` menetapkan `SET search_path = public, net, extensions` agar konsisten.

---

## 2. Urutan Konfigurasi, Deployment, dan Migrasi

Ikuti urutan ini agar saat trigger database mulai aktif, Edge Function dan secrets sudah siap menerima request:

### Langkah 1: Audit Read-Only Database Sebelum Migrasi
Jalankan di **Supabase Dashboard -> SQL Editor** untuk memeriksa trigger dan kolom existing sebelum menjalankan migrasi:

```sql
SELECT
    event_object_table AS table_name,
    trigger_name,
    action_timing,
    event_manipulation
FROM information_schema.triggers
WHERE trigger_schema = 'public'
  AND event_object_table IN ('applications', 'profiles', 'documents', 'notifications')
ORDER BY event_object_table, trigger_name;
```

Pastikan `on_application_created_notification`, `on_application_status_changed_notification`, dan `prevent_student_document_verification_changes` tetap ada dan tidak digandakan. Jika ada trigger verifikasi `profiles`/`documents` lama buatan teammate dengan nama lain, periksa dulu apakah fungsinya tumpang tindih sebelum menjalankan blok trigger verifikasi terkait.

### Langkah 2: Siapkan Credential & Webhook Secret (Di Luar Repository)
> **PENTING (Keamanan):**
> - **Jangan pernah** menyimpan file Service Account JSON Firebase, private key, service role key, OAuth token, atau `PUSH_WEBHOOK_SECRET` di dalam repository Git atau kode Flutter.

1. Di **Firebase Console** -> pilih project **`magangin-43241`** -> **Project Settings** -> **Service accounts** -> **Generate new private key**, lalu simpan file JSON di folder lokal di luar repository (misalnya `C:\secrets\magangin-firebase-sa.json`).
2. Buat `PUSH_WEBHOOK_SECRET` acak di PowerShell:

```powershell
$bytes = New-Object byte[] 32
[System.Security.Cryptography.RandomNumberGenerator]::Create().GetBytes($bytes)
$webhookSecret = [Convert]::ToBase64String($bytes)
$webhookSecret
```

### Langkah 3: Set Secrets di Supabase Edge Functions
Login dan link project (jalankan di folder root proyek):

```powershell
npx supabase login
npx supabase link --project-ref ospwxhxtphavutyypgzz
```

Encode file Service Account JSON ke Base64 agar aman di PowerShell (Edge Function mendukung JSON mentah maupun Base64):

```powershell
$saPath = "C:\secrets\magangin-firebase-sa.json"
$saBase64 = [Convert]::ToBase64String([System.IO.File]::ReadAllBytes($saPath))

npx supabase secrets set `
  FIREBASE_PROJECT_ID=magangin-43241 `
  PUSH_WEBHOOK_SECRET=$webhookSecret `
  FIREBASE_SERVICE_ACCOUNT_JSON=$saBase64
```

### Langkah 4: Deploy Edge Function
Deploy `send-push-notification` terlebih dahulu sebelum mengaktifkan trigger database:

```powershell
npx supabase functions deploy send-push-notification --no-verify-jwt
```

*(Flag `--no-verify-jwt` sesuai dengan [supabase/config.toml](config.toml). Validasi otorisasi tetap dilakukan ketat di dalam Edge Function menggunakan `x-webhook-secret`, `service_role` key, atau JWT user dengan `profiles.role = 'admin'`.)*

### Langkah 5: Simpan Webhook Secret di Supabase Vault
Jalankan di **Supabase Dashboard -> SQL Editor** menggunakan nilai `$webhookSecret` yang **sama persis** dengan `PUSH_WEBHOOK_SECRET`:

```sql
SELECT vault.create_secret(
    '<WEBHOOK_SECRET>',
    'magangin_push_webhook_secret',
    'Shared secret untuk trigger pg_net memanggil send-push-notification'
);
```

*(Opsional)* Jika URL project berbeda (misalnya project staging), simpan juga:

```sql
SELECT vault.create_secret(
    'https://<PROJECT_REF>.supabase.co/functions/v1/send-push-notification',
    'magangin_push_function_url',
    'Endpoint Edge Function send-push-notification'
);
```

### Langkah 6: Jalankan SQL Migration
Salin isi [20261201_push_notifications_backend.sql](migrations/20261201_push_notifications_backend.sql) dan jalankan melalui **Supabase Dashboard -> SQL Editor** (disarankan uji di project/branch staging terlebih dahulu sebelum production).

---

## 3. Testing & Verifikasi

### A. Unit Test Lokal (Node.js)
Proyek ini menyediakan test suite untuk Edge Function menggunakan runtime Node.js (`v23.6.0` terverifikasi):

```powershell
node --test supabase/functions/send-push-notification/lib.test.ts
```

> **Batasan Unit Test Lokal:** `InMemoryPushStore` mensimulasikan check-and-set secara single-thread, sehingga **tidak membuktikan** locking baris PostgreSQL pada konkurensi nyata. Atomicity `claim_notification_for_push()` dan eksekusi trigger `pg_net` wajib diuji pada database Supabase staging/test.

### B. Uji Staging / End-to-End (Gunakan Akun & Data Khusus Pengujian)
> Gunakan **akun mahasiswa dummy/test** (`<TEST_STUDENT_UUID>`) dan **lamaran/lowongan dummy**, **bukan data mahasiswa sungguhan**.

1. **Uji Penolakan Otorisasi (PowerShell)**
   - Tanpa kredensial -> harus mengembalikan `401 Unauthorized`:
     ```powershell
     $baseUrl = "https://ospwxhxtphavutyypgzz.supabase.co/functions/v1/send-push-notification"
     $body = @{
       user_id = "00000000-0000-4000-8000-000000000001"
       title   = "Test Unauthorized"
       body    = "Harus ditolak"
     } | ConvertTo-Json

     try {
       Invoke-RestMethod -Method Post -Uri $baseUrl -ContentType "application/json" -Body $body
     } catch {
       $_.Exception.Response.StatusCode.value__
     }
     ```
   - Dengan JWT mahasiswa biasa pada header `Authorization: Bearer <TEST_STUDENT_JWT>` -> harus mengembalikan `403 Forbidden`.

2. **Uji Direct Dispatch Terotorisasi (`x-webhook-secret`)**
   ```powershell
   $headers = @{ "x-webhook-secret" = $webhookSecret }
   $body = @{
     user_id = "<TEST_STUDENT_UUID>"
     title   = "Uji Push Magangin"
     body    = "Notifikasi uji dari Edge Function"
   } | ConvertTo-Json

   Invoke-RestMethod -Method Post -Uri $baseUrl -Headers $headers -ContentType "application/json" -Body $body
   ```
   - Jika `<TEST_STUDENT_UUID>` tidak memiliki row di `device_tokens`: `push_status = "no_device"`, record tetap tersimpan di `public.notifications`.
   - Jika `<TEST_STUDENT_UUID>` login di 2 perangkat uji: `total_devices = 2`, `delivered = 2`, `push_status = "sent"`, kedua HP menerima push.

3. **Uji Workflow Otomatis Status Lamaran & `is_read`**
   - Ubah `status` lamaran **milik akun test** di `public.applications` (misalnya menjadi `'reviewing'` atau `'interview'`).
   - Pastikan:
     1. Hanya **1** row notifikasi baru yang dibuat oleh trigger existing (`on_application_status_changed_notification`).
     2. `trg_notifications_dispatch_push` memanggil Edge Function dan push masuk ke HP uji.
     3. Saat `is_read` diubah menjadi `true` dari aplikasi, tidak ada push ulang yang terkirim.

---

## 4. Pemeriksaan Error & Mekanisme Recovery

### A. Memantau Status Pengiriman & Antrean `pg_net`
Jalankan di **Supabase Dashboard -> SQL Editor**:

```sql
-- Cek notifikasi yang gagal, no_device, atau masih processing terlalu lama
SELECT
    id,
    user_id,
    push_status,
    push_retry_count,
    push_error,
    push_request_id,
    push_attempted_at,
    push_sent_at,
    created_at
FROM public.notifications
WHERE push_status IN ('pending', 'processing', 'partial', 'failed')
ORDER BY created_at DESC
LIMIT 50;
```

```sql
-- Cek respons HTTP dari pg_net untuk push_request_id tertentu
SELECT id, status_code, error_msg, created
FROM net._http_response
ORDER BY created DESC
LIMIT 20;
```

- Jika `push_error` berisi `Vault secret magangin_push_webhook_secret belum dikonfigurasi`: buat secret Vault sesuai Langkah 5 lalu jalankan recovery.
- Jika `push_status = 'processing'` sudah lebih dari 5 menit (300 detik), kemungkinan worker Edge Function mengalami timeout/crash sebelum selesai memperbarui status.

### B. Menjalankan Recovery Batch atau Retry Manual
Edge Function menyediakan mode recovery yang aman terhadap pengiriman ganda (menggunakan `claim_notification_for_push()` dengan batas maksimal `3` kali percobaan):

1. **Recovery semua notifikasi `processing` yang stuck (> 5 menit) atau `pending` tertinggal (> 60 detik):**
   ```powershell
   $headers = @{ "x-webhook-secret" = $webhookSecret }
   $recoverBody = @{ action = "recover"; limit = 20 } | ConvertTo-Json
   Invoke-RestMethod -Method Post -Uri $baseUrl -Headers $headers -ContentType "application/json" -Body $recoverBody
   ```

2. **Retry manual untuk satu notifikasi berstatus `failed` (maksimal 3 total percobaan):**
   ```powershell
   $retryBody = @{
     user_id         = "<TEST_STUDENT_UUID>"
     notification_id = "<NOTIFICATION_UUID>"
     title           = "<JUDUL_SAMA>"
     body            = "<ISI_SAMA>"
     retry           = $true
   } | ConvertTo-Json
   Invoke-RestMethod -Method Post -Uri $baseUrl -Headers $headers -ContentType "application/json" -Body $retryBody
   ```
