# J.A.R.V.I.S. — Android assistant

This repository transforms the BlueAI prototype into J.A.R.V.I.S., an Android personal assistant designed for phones such as the Samsung Galaxy A16.

## Android milestone 1 (2.0.0)
- Kotlin + Jetpack Compose dark-blue interface and animated central orb
- Cloud AI chat through a private backend
- Conversation history stored locally with Preferences DataStore
- Android speech recognition input
- Android Text-to-Speech output using the en-GB locale where supported
- Clear connection and provider error messages; no fabricated AI responses

## Build the Android APK
The **Build J.A.R.V.I.S. APK** GitHub Actions workflow runs on pushes to main and can also be started manually. After a successful run, open Actions, select the latest successful run, and download the `JARVIS-debug-apk` artifact.

## Private backend
The Android app calls a private HTTPS backend at `POST /chat`. The backend code is in `backend/server.mjs` and uses Node.js 20 or later with no third-party packages.

The backend keeps the provider API key on the server, requires a separate access token, limits request size and applies a basic per-IP rate limit. Its default bind address is `127.0.0.1`. Do not expose it directly to the public internet: a trusted adult/server administrator must deploy it behind HTTPS and add suitable authentication, monitoring and stronger rate limiting before remote use.

A trusted adult must manage any provider account, billing and server credentials. Copy `backend/.env.example` into a private server-side environment file, replace the placeholder values there, and never commit real credentials. The Android app does not contain the provider API key. The access token is entered at runtime and kept only in app memory.

## Current limitations
Camera understanding, OCR, screen capture analysis, wake-word listening, reminders, device controls, web research and agent tool execution are not implemented yet. The app must not claim these operations are available until their Android components are added and tested.

## Roadmap
1. AI chat + local history + speech (current milestone)
2. Camera vision and OCR with explicit camera permission
3. User-consented screen capture and visual question answering
4. Device integrations, reminders, editable memory and agent tools
5. Backend hardening, automated tests, release signing and device verification
