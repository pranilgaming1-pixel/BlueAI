# BlueTune — Android music player

BlueTune is a native Android music player based on [Convx](https://github.com/cosmictaserdev-creator/Convx), using Kotlin, Jetpack Compose and AndroidX Media3.

The upstream Convx source, GPL-3.0 license, NOTICE and third-party attribution files are retained. BlueTune is a modified derivative; see [LICENSE](LICENSE) and [NOTICE](NOTICE).

## Build

Requires JDK 21, Android SDK 37, NDK 27.0.12077973 and CMake 3.22.1.

```bash
./gradlew :app:assembleUniversalFossDebug
```

The universal FOSS debug APK supports 64-bit ARM and x86_64 devices. The GitHub Actions workflow builds and uploads the APK for each migration-branch update.

## Upstream

Original project: https://github.com/cosmictaserdev-creator/Convx
License: GNU General Public License v3.0.
