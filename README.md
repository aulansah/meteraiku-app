# MeteraiKu App

Flutter client for **MeteraiKu** — stamp PDF documents with a verifiable QR proof-of-stamping mark from your phone.
Backend: [meteraiku-api](https://github.com/aulansah/meteraiku-api).

> **Status:** MVP against mock providers. The mark placed on documents is a MeteraiKu proof-of-stamping QR,
> **not** an official e-Meterai. The app has been syntax-checked but not yet run through `flutter analyze` in CI —
> see [Progress](#progress).

## Features

| Area | Screens |
|---|---|
| Onboarding | Login, Register, OTP, Forgot / reset password |
| Account readiness | Identity verification (KTP + selfie), PIN setup — the app resumes at the right step from `GET /me` |
| Wallet | Balance in stamp units, transaction history |
| Purchase | Quantity + price summary, payment method, pending state with polling (+ debug-only payment simulation) |
| Documents | Upload PDF, list with status filters, detail with QR proof and download |
| Stamping | Real PDF page rendering, page selector, draggable mark, live signature-zone check, confirmation, PIN pad, failure handling |
| Other | Notifications (mark all read), profile, logout |

## Architecture

Feature-first folders with a thin repository per feature and a single HTTP client:

```
lib/
  core/
    api/          ApiClient: JSON + multipart, error envelope → ApiException, auto refresh
    files/        pdf_saver (conditional import: mobile file vs browser download)
    navigation/   AuthGate (routes by account status), RootShell (bottom nav)
    storage/      TokenStorage (flutter_secure_storage)
    theme/        colors and theme from the design system
  features/
    auth/ identity/ home/ wallet/ payment/ document/ stamping/ notification/ profile/
```

Key decisions:

- **Single `ApiClient`.** On `401 UNAUTHORIZED` it refreshes once and retries; concurrent 401s share one refresh
  future, because refresh tokens are single-use on the server. If refresh fails the user is sent back to Login.
- **Server decides the next screen.** `AuthGate` reads `GET /me` (`unverified` → OTP, `pending_verification` → identity,
  verified without PIN → PIN setup, otherwise home).
- **Idempotency per intent.** The stamping screen creates one `Idempotency-Key` per stamping attempt and keeps it on
  timeouts/network errors, so retrying never charges twice; a new key is created only when the server rejected the attempt.
- **Normalized coordinates.** The stamp position is sent as 0..1 of the page, independent of screen size; the
  signature zone uses the same constants as the backend.
- **State management:** `StatefulWidget` + `setState`. Screens are small and mostly request/response. Moving to
  Riverpod is listed in [Progress](#progress).

## Running

Requirements: Flutter 3.19+, a running [meteraiku-api](https://github.com/aulansah/meteraiku-api).

```bash
flutter pub get
flutter run -d chrome   # backend at http://localhost:8080
flutter run             # Android emulator → http://10.0.2.2:8080
flutter run --dart-define=API_BASE_URL=http://192.168.1.10:8080/api/v1   # physical device
```

Platform notes (already applied in this repo):

- Android: `INTERNET` permission and `usesCleartextTraffic="true"` for the local HTTP backend.
- Web: `web/index.html` loads pdf.js (required by `pdfx` to render pages).

### Trying the full flow

1. Register — in local mode the OTP is shown on screen as `[DEV]`.
2. Verify identity with any two images (the mock provider approves), then set a PIN.
3. Buy credits → choose a method → **Simulate successful payment** (debug builds only).
4. Stamp a document: pick a PDF, choose the page, drag the mark, confirm, enter PIN.
5. Download the result and scan its QR with a phone camera.

## Progress

- [x] All MVP flows wired to the API
- [x] Auto token refresh and session-expiry handling
- [x] Real PDF rendering for positioning; web + mobile download
- [ ] `flutter analyze` / `flutter test` clean in CI
- [ ] Widget tests for stamping and payment screens
- [ ] Riverpod state management
- [ ] iOS project (`flutter create . --platforms ios`, plus `NSAllowsLocalNetworking`)
- [ ] Biometric unlock, push notifications

Interview notes (Bahasa Indonesia): [docs/interview/flutter-client.md](docs/interview/flutter-client.md).

## Git workflow

`master` (releases) · `qa` (testing) · `dev` (integration) · `feature/<name>` from `dev`, merged with `--no-ff` · [Conventional Commits](https://www.conventionalcommits.org/).
