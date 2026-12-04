# MunimAI — Full Project Architecture & Roadmap (`PROJECT_PLAN.md`)

> **Version:** 1.0.0+1  
> **Last Updated:** 2026-12-04  
> **Mobile Repo:** `https://github.com/dassuman126/MunimAi.git` (`main`)  
> **Admin Repo:** `https://github.com/dassuman126/MunimAdmin.git` (`main`)  
> **Live Admin Console:** `https://munim-admin.vercel.app`  
> **Supabase Project:** `munim-ai` (`ap-south-1` Mumbai) — `https://ukruituaknhckawmengx.supabase.co`

---

## 1. Product Vision & Privacy-First Architecture

**MunimAI** is a privacy-first personal AI accountant & expense tracker built for Indian users (INR `₹`, UPI, Cash, Bank, Credit Card, Indian Nationalized Banks, English / हिन्दी / বাংলা).

### Zero-Knowledge Data Boundary
- **Strictly On-Device (or User's Own Google Drive):**
  - All transactions, bank/UPI/cash/credit-card balances, budgets, savings goals, recurring subscriptions, receipts, and AI chat history stay **100% local** in SQLite (`munim_ai.db`).
  - **Pro** users can optionally back up and restore their full JSON ledger directly to their own **Google Drive `appDataFolder`** (tied to their Gmail account).
- **Supabase Cloud Metadata Only (Zero Financial Records):**
  - Supabase stores **only** `user_profiles`, `app_config`, `admin_settings`, `admin_notifications`, and `support_tickets`.
  - No transaction amounts, merchants, notes, account balances, or bank statement rows are ever uploaded to Supabase or Vercel.

```
┌─────────────────────────────────────────┐
│          User's Android / iOS           │
│                                         │
│  ┌───────────────────────────────────┐  │      ┌──────────────────────────┐
│  │ Local SQLite (munim_ai.db v2)     │◄─┼─────►│ User's Google Drive      │
│  │ • accounts (Bank/UPI/Cash/Card)   │  │ Pro  │ (appDataFolder backup)   │
│  │ • transactions, budgets, goals    │  │      └──────────────────────────┘
│  │ • recurring_rules, ai_messages    │  │
│  │ • categories, ai_memory           │  │
│  └───────────────────────────────────┘  │
│                                         │
│  ┌───────────────────────────────────┐  │      ┌──────────────────────────┐
│  │ Privacy-Safe Sync (Supabase)      │◄─┼─────►│ Supabase Postgres + Auth │
│  │ • auth & user_profiles            │  │      │ (Metadata & Admin Only)  │
│  │ • plan, is_blocked, ai_chats_today│  │      └────────────▲─────────────┘
│  │ • admin_notifications, tickets    │  │                   │
│  └───────────────────────────────────┘  │      ┌────────────▼─────────────┐
└─────────────────────────────────────────┘      │ Vercel Admin Console     │
                                                 │ munim-admin.vercel.app   │
                                                 └──────────────────────────┘
```

---

## 2. Tech Stack

### Mobile Application (`c:\xampp\htdocs\munim_ai`)
- **Framework:** Flutter `3.38.1` / Dart `3.10.0`
- **State & Navigation:** `flutter_riverpod` (`2.6.1`), `go_router` (`14.8.1`)
- **Local Storage & Security:** `sqflite` (`2.4.2+1`), `flutter_secure_storage` (`9.2.4`), `shared_preferences` (`2.5.5`), `local_auth` (`2.3.0`)
- **Charts, Localization & Exports:** `fl_chart` (`0.70.2`), `google_fonts`, `intl`, `pdf`, `printing`, `share_plus`
- **AI, Voice, OCR & Imports:**
  - Voice input: `speech_to_text` (`7.4.0`) + Android native `RECORD_AUDIO` bridge in `MainActivity.kt`
  - Bill OCR (Pro): `google_mlkit_text_recognition` (`0.16.0`) + `image_picker` (`1.2.3`)
  - Multi-provider AI: On-device `FreeProvider`, plus BYOK (`GeminiProvider`, `ClaudeProvider`, `OpenAiProvider`, `OpenRouterProvider`)
  - Bank Statements: `excel` (`4.0.6`), `csv` (`6.0.0`), `file_picker` (`9.2.3`)
  - Gmail & Drive Backup (Pro): `google_sign_in` (`7.2.0`) + Google Drive REST API v3 over `http`
  - Notifications: `flutter_local_notifications` (`18.0.1`)

### Admin Dashboard (`c:\xampp\htdocs\munim_ai\admin_dashboard`)
- **Framework:** Next.js (`^15.5.29`, App Router) + React `19` + TypeScript `5`
- **Styling & Icons:** Tailwind CSS `v4` (`@tailwindcss/postcss`), `lucide-react`
- **Database Client:** `@supabase/supabase-js` (`^2.49.1`)
- **Hosting:** Vercel (`vercel.json`)

---

## 3. Codebase Structure

### Flutter Mobile App (`lib/`)
| Path | Responsibility |
| --- | --- |
| `lib/main.dart` | App entry, GoRouter routes (`/`, `/auth`, `/accounts`, `/bank-import`, `/notifications`, `/analytics`, `/settings`), onboarding/auth/lock/block gating |
| `lib/core/theme/app_theme.dart` | Material 3 Light & Dark themes, `AppColors`, `FinanceColors`, `AiInsightCard` |
| `lib/core/l10n/app_strings.dart` | English (`en`), Hindi (`hi`), Bengali (`bn`) localized UI strings |
| `lib/core/utils/formatters.dart` | INR formatting, compact currency, date/month keys |
| `lib/domain/models/finance_models.dart` | `AccountItem`, `CategoryItem`, `TransactionItem`, `BudgetItem`, `GoalItem`, `RecurringRule`, `AiChatMessage`, `UserProfile`, `AdminNotificationItem` |
| `lib/data/db/app_database.dart` | SQLite schema v2, CRUD, demo seeding, `exportBackupPayload()`, `restoreBackupPayload()` |
| `lib/data/services/smart_parser_service.dart` | SMS/text parser, `parseVoiceOrCommand()` (expense/income/subscription/fetch), `parseReceiptText()` |
| `lib/data/services/ai_provider.dart` | Offline `FreeProvider` + Gemini, Claude, OpenAI, OpenRouter adapters |
| `lib/data/services/bill_ocr_service.dart` | ML Kit text recognition for Pro bill scanning |
| `lib/data/services/sms_import_service.dart` | Play-Protect-safe batch SMS paste/clipboard parser (no `READ_SMS` permission) |
| `lib/data/services/bank_statement_import_service.dart` | `.xlsx` & `.csv` parser for all 12 Indian Nationalized Banks + private banks |
| `lib/data/services/google_drive_backup_service.dart` | Google Sign-In (`v7.2.0` API), Google Drive `appDataFolder` upload/restore, local JSON export/import |
| `lib/data/services/supabase_service.dart` | Privacy-safe REST/Auth sync for profiles, plans, block status, usage counts, notifications, support tickets |
| `lib/data/services/export_report_service.dart` | Monthly AI PDF report & CSV ledger export |
| `lib/data/services/notification_service.dart` | Local budget threshold & admin announcement push notifications |
| `lib/data/services/security_service.dart` | Encrypted API key & PIN storage, biometric auth |
| `lib/providers/*.dart` | `financeProvider`, `settingsProvider`, `aiChatProvider`, `authProvider` |
| `lib/features/accounts/accounts_screen.dart` | Add/edit/delete Bank, UPI, Cash & Credit Card balances and credit limits |
| `lib/features/auth/auth_screen.dart` | Login (Gmail or Username/Email + Password), Registration, Guest Demo mode |
| `lib/features/ai_chat/ai_chat_screen.dart` | Voice microphone input, live transcript, quick command chips, daily cap status |
| `lib/features/import/bank_statement_import_screen.dart` | Bank selector, Excel/CSV upload, row preview & bulk import |
| `lib/features/import/sms_import_sheet.dart` | Pro batch SMS clipboard/paste parser sheet |
| `lib/features/notifications/notifications_screen.dart` | In-app admin broadcast inbox |
| `lib/features/dashboard/dashboard_screen.dart` | Net worth hero, accounts strip, quick smart actions, pie chart, anomaly radar |
| `lib/features/transactions/*.dart` | Transaction list, filters, add/edit sheet with Pro Bill OCR & smart parse |
| `lib/features/budgets/`, `goals/`, `analytics/`, `settings/`, `onboarding/`, `security/` | Budgets, goals, 6-month trend/heatmap analytics, backup/settings, lock screen |

### Admin Dashboard (`admin_dashboard/`)
| Path | Responsibility |
| --- | --- |
| `supabase/schema.sql` | Supabase DDL + RLS + Data API `GRANT`s for `user_profiles`, `app_config`, `admin_settings`, `admin_notifications`, `support_tickets` |
| `src/lib/supabase.ts` | Typed Supabase client, sample fallback data, SHA-256 helper |
| `src/components/Charts.tsx` | SVG Weekly Signups/Upgrades chart, Plan Donut chart, AI Engine breakdown bars |
| `src/components/AdminConsole.tsx` | Admin auth gate, Overview KPIs, Users (block/unblock/plan/reset cap), Subscriptions, AI Usage config, Notifications composer, Support tickets, Settings (change admin password) |

---

## 4. Implemented Features (v1.0)

- [x] **Multi-Account Balances:** Bank, UPI, Cash, Credit Card (with credit limit & utilization bar)
- [x] **Voice AI Commands:** Add expenses, income, recurring subscriptions, and fetch/filter transactions via speech-to-text
- [x] **Daily Usage Limits:** Free tier cap (default `10/day`, remotely configurable from Admin Console); unlimited for Pro
- [x] **Pro Bill Scanner (OCR):** On-device ML Kit text extraction from camera/gallery receipts
- [x] **Pro SMS Batch Import:** Play-Protect-clean clipboard/paste parser (removed `READ_SMS` to avoid sideload blocks)
- [x] **Nationalized Bank Excel/CSV Import:** Auto-detect & dedicated support for SBI, PNB, Bank of Baroda, Canara Bank, Union Bank, Bank of India, Indian Bank, Central Bank, IOB, UCO Bank, Bank of Maharashtra, Punjab & Sind Bank, plus HDFC, ICICI, Axis, Kotak
- [x] **Auth & Registration:** Gmail / Google Sign-In, Username or Email + Password login, Registration, Demo mode
- [x] **Pro Backup & Restore:** Google Drive (`appDataFolder`) backup/restore + portable JSON export/import
- [x] **Admin Console (Vercel + Supabase):** Overview analytics, user & subscription blocking, plan management, push/in-app notifications, support ticket resolution, admin password change

---

## 5. Future Roadmap (Making MunimAI Production-Grade & Advanced)

### Phase 1 — Production Security & Store Readiness (v1.1)
1. **Strict Supabase RLS & Server-Side Admin API Routes:**
   - Move admin mutations (`block user`, `change plan`, `update app_config`, `send notification`, `change admin password`) into Next.js App Router API routes (`/api/admin/*`) using `SUPABASE_SERVICE_ROLE_KEY` + signed HTTP-only admin session cookies (`jose` / JWT) instead of client-side `anon` writes.
   - Tighten Supabase RLS policies so mobile users (`auth.uid() = id`) can only read/update their own `user_profiles` row and cannot modify `is_blocked` or `plan`.
2. **Real Google OAuth & Firebase / Google Cloud Configuration:**
   - Register package `com.munimai.app.munim_ai` + release SHA-1 fingerprint (`keytool -list -v -keystore android/app/munim-release.jks`) in Google Cloud Console.
   - Pass `--dart-define=GOOGLE_WEB_CLIENT_ID=...` at build time so native Google Sign-In and Google Drive `appDataFolder` work with zero manual fallback.
   - Enable Google OAuth provider in Supabase Authentication.
3. **Encrypted Cloud Backups (AES-256):**
   - Encrypt `munim_ai_backup.json` client-side with a user passphrase or PBKDF2 key before uploading to Google Drive or exporting locally.
4. **Play Store / App Store Release Pipeline:**
   - Build signed `.aab` (`flutter build appbundle --release`) for Google Play Store.
   - Optionally add an `sms_inbox` flavor (using Android's `NotificationListenerService` or Play Store SMS declaration) only if distributed via Google Play with approved permissions.

### Phase 2 — Monetization & Hosted AI Backend (v1.2)
1. **Hosted AI Proxy (`Pro Hosted` ₹30/month):**
   - Add a Vercel Edge/Serverless endpoint (`/api/ai/chat`) holding the server-side Gemini/OpenAI key.
   - Verify the user's Supabase JWT + check `is_blocked == false` and `plan == 'pro_hosted'` before forwarding sanitized aggregated summary context (`FinancialContextSummary`) — never raw ledger rows.
2. **Razorpay / Google Play Billing Integration:**
   - Implement UPI / Card subscription checkout via Razorpay (or Play Billing `in_app_purchase` for Play Store compliance) with webhook verification (`/api/webhooks/razorpay`) updating `user_profiles.plan` and renewal dates in Supabase.
3. **Real Push Notifications (FCM):**
   - Integrate Firebase Cloud Messaging so admin broadcasts wake the phone even when the app is closed (currently synced on launch/refresh via `admin_notifications`).

### Phase 3 — Advanced AI & Financial Intelligence (v2.0)
1. **PDF Bank Statement Parser:**
   - Extend `BankStatementImportService` to parse password-protected PDF e-statements (common for SBI/HDFC/ICICI) using on-device PDF text extraction + table heuristics.
2. **Multilingual Voice Commands (Hindi & Bengali):**
   - Support `hi_IN` and `bn_IN` locales in `SpeechToText` and extend `SmartParserService` with Hindi/Hinglish/Bengali expense/income/subscription phrases (e.g., *"Swiggy pe 350 kharch kiya UPI se"*).
3. **Smart Tax & GST / 80C Assistant:**
   - Tag business/deductible expenses (80C, 80D, HRA, GST input credit), generate annual CA-ready Excel & PDF tax summary packs.
4. **Investment, Mutual Fund & Net Worth Tracker:**
   - Track FD/RD, PPF, EPF, Stocks/Mutual Funds (CAS statement import), and EMI amortization schedules with XIRR calculation.
5. **Shared Family / Business Khata Ledger (End-to-End Encrypted):**
   - Optional shared expense workspace or small-business Munim ledger with customer/vendor Udhaar (credit/debit) reminders via WhatsApp/PDF invoices.

### Phase 4 — Growth & Observability (v3.0)
1. **Automated Testing & CI/CD (GitHub Actions):**
   - Run `flutter analyze`, `flutter test`, and integration tests on every PR; auto-build release APK/AAB artifacts.
   - Add Playwright E2E + Vitest tests for `admin_dashboard`.
2. **Admin Console Enhancements:**
   - Real weekly cohort queries in Supabase SQL views instead of static trend series, automated alert webhooks (Slack/Email on error spikes or failed renewals), and audit log table (`admin_audit_logs`) for every block/unblock/plan change.

---

## 6. Build, Test & Deployment Runbook

### Mobile App Commands (`c:\xampp\htdocs\munim_ai`)
```powershell
# 1. Static analysis & unit tests
D:\flutter\flutter\bin\flutter.bat analyze
D:\flutter\flutter\bin\flutter.bat test

# 2. Build release-signed demo APK (uses android/key.properties)
D:\flutter\flutter\bin\flutter.bat build apk --release
# Output: build\app\outputs\flutter-apk\app-release.apk

# 3. Build Play Store App Bundle (future release)
D:\flutter\flutter\bin\flutter.bat build appbundle --release
```

### Admin Dashboard Commands (`c:\xampp\htdocs\munim_ai\admin_dashboard`)
```powershell
# 1. Local development
npm.cmd install
npm.cmd run dev

# 2. Production verification build
npm.cmd run build

# 3. Deploy updates (auto-deploys to https://munim-admin.vercel.app via GitHub main)
git add .
git commit -m "Describe admin console update"
git push origin main
```

### Key Credentials & Files to Keep Safe (Gitignored)
- `android/key.properties` and `android/app/munim-release.jks` — **Back up securely offline!** Losing the keystore prevents updating the app on Google Play under the same package ID (`com.munimai.app.munim_ai`).
- `admin_dashboard/.env.local` — Local Supabase environment variables.
- Default Admin Console credentials (`admin@munimai.app` / `Admin@1234`) — Update immediately via **Settings → Change Admin Password** on `https://munim-admin.vercel.app`.
