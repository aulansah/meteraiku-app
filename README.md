# MeteraiKu — aplikasi Flutter

Flutter client for [meteraiku-api](https://github.com/aulansah/meteraiku-api): stamp a PDF from your phone and get a
document whose QR code anyone can scan to check the stamping record. The web version and the admin panel live in
[meteraiku-web](https://github.com/aulansah/meteraiku-web); an account works in both.

![Flutter CI](https://github.com/aulansah/meteraiku-app/actions/workflows/ci.yml/badge.svg)

> The mark is an original MeteraiKu proof-of-stamping QR, **not** an official Indonesian e-Meterai.

## Design

Figma file: [MeteraiKu — design system](https://www.figma.com/design/b1KxvQmVu9FGNz78EZvOTR). Brand: hijau `#1B4D3E`,
emas `#C9A24B`, latar `#F7F8F7`. The Figma color, spacing and radius variables map to `lib/core/theme/app_colors.dart`
and `app_theme.dart`; the web app uses the same tokens in `src/styles/base.css`. The stamp mark is
`lib/features/stamping/stamp_mark.dart`.

## Progress

- [x] **Onboarding** — login, register, OTP, forgot / reset password
- [x] **Account readiness** — identity verification (KTP + selfie), PIN setup; the app resumes at the right step from
  `GET /me`
- [x] **Wallet** — balance in stamp units, transaction history
- [x] **Purchase** — quantity and price summary, payment method, pending state with polling, debug-only payment simulation
- [x] **Documents** — upload a PDF, list with status filters, detail with QR proof, SHA-256 and download
- [x] **Stamping** — real PDF page rendering (`pdfx`), page selector, draggable mark, live signature-zone check,
  confirmation, PIN pad, idempotent submit, failure handling
- [x] **Other** — notifications (mark all read), profile, logout, automatic token refresh, session-expiry handling
- [x] CI — GitHub Actions: `flutter analyze` on every push and pull request
- [ ] Screens for identities waiting for admin review or rejected with a reason (the web app has them)
- [ ] Widget tests for the stamping and payment screens
- [ ] Riverpod state management
- [ ] iOS project, biometric unlock, push notifications

## Quick start

1. **Run the backend** (in the `meteraiku-api` folder):

   ```bash
   docker compose up -d
   go run ./cmd/api
   curl.exe http://localhost:8080/healthz
   ```

2. **Check your Flutter version** — this app needs Dart 3.3+:

   ```bash
   flutter --version   # if older: flutter upgrade
   ```

3. **Generate platform folders** (first time only; existing files are kept):

   ```bash
   flutter create --org com.meteraiku --project-name meteraiku_mobile --platforms android,web .
   ```

4. **Install packages and check:**

   ```bash
   flutter pub get
   flutter analyze
   ```

5. **Run:**

   | Target | Command | API URL used |
   |---|---|---|
   | Android emulator | `flutter run` | `http://10.0.2.2:8080/api/v1` |
   | Chrome | `flutter run -d chrome` | `http://localhost:8080/api/v1` |
   | Physical phone (same Wi-Fi) | `flutter run --dart-define=API_BASE_URL=http://<laptop-ip>:8080/api/v1` | your laptop's IP |

   Register a new account; in local mode the OTP is shown on screen. Identities are approved automatically by default.
   If the API runs with `IDENTITY_AUTO_APPROVE=false`, approve the identity in meteraiku-web, then reopen the app.

### Trying the full flow

1. Register and enter the OTP.
2. Verify your identity with two photos, then set a 6-digit PIN.
3. Buy credits → choose a method → **Simulasikan pembayaran berhasil** (debug builds only).
4. Stamp a document: pick a PDF, choose the page, drag the mark away from the signature zone, confirm, enter the PIN.
5. Download the result and scan its QR with a phone camera. To open the page from a phone, start the API with
   `PUBLIC_BASE_URL=http://<laptop-ip>:8080`.

## Architecture

Feature-first folders with a thin repository per feature and one HTTP client:

```
lib/
  core/
    api/          ApiClient: JSON + multipart, error envelope → ApiException, automatic refresh
    files/        pdf_saver (conditional import: file on mobile, browser download on web)
    navigation/   AuthGate (routes by account status), RootShell (bottom navigation)
    storage/      TokenStorage (flutter_secure_storage)
    theme/        colors and theme from the design system
  features/
    auth/         login, register, OTP, forgot password
    identity/     identity verification, PIN setup
    home/         balance and recent documents
    wallet/       transaction history
    payment/      purchase, payment
    document/     upload, list, detail
    stamping/     positioning, confirmation, stamp mark
    notification/ profile/
```

Request flow:

```
Screen (setState) → Repository → ApiClient (Bearer token, refresh on 401) → meteraiku-api
                 ↑ data or ApiException(code, message, retryable)
```

Key decisions:

- **One `ApiClient`.** On `401` it refreshes once and retries. Concurrent 401s share one refresh future, because
  refresh tokens are single-use on the server. If the refresh fails the user goes back to Login.
- **The server decides the next screen.** `AuthGate` reads `GET /me`: `unverified` → OTP, `pending_verification` →
  identity, verified without PIN → PIN setup, otherwise home.
- **Idempotency per intent.** The stamping screen creates one `Idempotency-Key` per attempt and keeps it on timeouts and
  network errors, so retrying never uses two credits; a new key is created only after the server answered.
- **Normalized coordinates.** The stamp position is sent as 0..1 of the page, independent of screen size; the signature
  zone uses the same constants as the API and the web app.
- **State management:** `StatefulWidget` + `setState`. Screens are small and mostly request/response; Riverpod is on the
  list above.

## Troubleshooting

| Problem | Fix |
|---|---|
| "Tidak dapat terhubung ke server" | Backend not running, or wrong URL for your target (see the table above). On a physical phone use the laptop IP and allow port 8080 in Windows Firewall. |
| Android: "Cleartext HTTP traffic not permitted" | Add `android:usesCleartextTraffic="true"` to `<application>` in `android/app/src/main/AndroidManifest.xml` (local HTTP backend only). |
| Android build: minSdk error from `flutter_secure_storage` | Set `minSdk = 23` (or higher) in `android/app/build.gradle(.kts)`. |
| PDF pages do not render on web | `web/index.html` must load pdf.js (required by `pdfx`). |
| QR opens `localhost` on the phone | Start the API with `PUBLIC_BASE_URL=http://<laptop-ip>:8080` and stamp a new document. |
| `pub get` version conflict | Run `flutter --version`; the version ranges may need adjusting for your SDK. |

Interview notes (Bahasa Indonesia): [docs/interview/flutter-client.md](docs/interview/flutter-client.md).

## Git workflow

`master` (releases) · `qa` (testing) · `dev` (integration) · one `feature/<name>` branch per feature from `dev`, merged
back with `--no-ff` · [Conventional Commits](https://www.conventionalcommits.org/).
