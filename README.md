# BlueTune

BlueTune is migrating to a Flutter-based, cross-platform free music player.

## Foundation
- Flutter app for Android and iOS
- Riverpod dependency injection
- just_audio + audio_service background playback foundation
- Jamendo repository for legal open-licence music discovery
- Download manager with temporary-file validation
- Dark music-player navigation and mini-player

## Jamendo setup
Create an application at https://developer.jamendo.com/ and run:

```sh
flutter run --dart-define=JAMENDO_CLIENT_ID=YOUR_CLIENT_ID
```

A mobile client ID is visible in the app binary and must not be treated as a secret.

## Legal use
Streaming is intended for tracks available under their applicable Jamendo licences. The app must show artist and licence credits. It does not scrape Spotify or YouTube.
