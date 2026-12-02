# BlueTune — Android music player

BlueTune is a standalone offline-first Android music player for local audio files.

## Features in this build
- Dark navy and cyan player interface
- Import audio files from the phone using Android's document picker
- Local music library and search
- Play, pause, previous and next
- Background playback through Android Media3 MediaSessionService
- Android media notification and system media controls
- Favourites within the current app session

## Build
The **Build BlueTune APK** GitHub Actions workflow builds a debug APK on pushes to main or when manually started. Download the `BlueTune-debug-apk` artifact from the successful run.

## Notes
- This player plays audio files that the user selects from their own device. It does not download copyrighted music or provide a streaming catalogue.
- The Android document picker grants access only to files the user chooses; no broad storage permission is required.
- Release signing and testing on a physical Samsung Galaxy A16 remain to be completed.
