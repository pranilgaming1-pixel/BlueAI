# J.A.R.V.I.S. — Android assistant

This repository is being transformed from the BlueAI prototype into J.A.R.V.I.S., an Android assistant for phones such as the Samsung Galaxy A16.

## Current milestone (2.0.0)
- Kotlin + Jetpack Compose dark-blue interface and animated orb
- Real cloud AI chat through the OpenAI Chat Completions API (gpt-4o-mini)
- Conversation history stored locally with Preferences DataStore
- Android speech recognition input
- Android Text-to-Speech output using en-GB where supported
- Honest network/API error messages; no fabricated AI responses

## Build
Open the repository in Android Studio or use the **Build J.A.R.V.I.S. APK** GitHub Actions workflow. Download the debug APK artifact after a successful build.

## AI connection and key safety
For this development milestone, the user enters their own API key in the app. It is held in app memory only and is not written to GitHub or conversation history. This direct mobile integration is suitable only for personal testing: keys in a distributed client can potentially be extracted. Before public distribution, move provider credentials to a private backend and have the app authenticate to that backend. Never commit API keys.

API usage may incur charges under the provider account. No key is included in this repository.

## Roadmap
1. AI chat + persistent history + voice (current milestone)
2. Camera image understanding and OCR
3. User-consented screen capture and visual question answering
4. Device integrations, reminders, memory controls and agent tools
5. Backend proxy, security hardening, automated tests and release signing

## Honest limitations
Screen capture, camera analysis, wake-word listening, reminders and device controls are not implemented in this milestone. The app must not claim those operations are available until their Android components are added and tested.