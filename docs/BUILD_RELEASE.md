# Obfuscated release builds

Release builds are compiled with Dart's build-time obfuscation, which renames classes, functions and fields in the AOT snapshot. It covers the whole app, including the network / request-handling layer (`lib/core/network/`, `lib/data/repositories/`), with no code changes.

Always pass both flags; `--split-debug-info` is required by `--obfuscate` and writes the symbol files needed to read crash stack traces.

## Script

```bash
API_BASE_URL=https://api.killzone.ir/api/v1 tool/build_release.sh appbundle   # Play Store .aab
API_BASE_URL=https://api.killzone.ir/api/v1 tool/build_release.sh apk         # per-ABI APKs
API_BASE_URL=https://api.killzone.ir/api/v1 tool/build_release.sh ipa         # iOS
```

Add `API_PINS=<LIVE_PIN>,<BACKUP_PIN>` (and optionally `API_PINNED_HOSTS`, `BLOCK_PROXY`) to turn on certificate pinning; see [SECURITY.md](SECURITY.md). Without `API_PINS` the script warns and builds without pinning.

## Android (App Bundle)

```bash
flutter build appbundle --release \
  --obfuscate --split-debug-info=build/symbols/android \
  --dart-define=API_BASE_URL=https://api.killzone.ir/api/v1 \
  --dart-define=PINNING_ENABLED=true \
  --dart-define=API_PINS=sha256/<LIVE_PIN>,sha256/<BACKUP_PIN>
```

Output: `build/app/outputs/bundle/release/app-release.aab`, signed with the keystore from `android/key.properties` (see the README). Per-ABI APKs: same flags with `flutter build apk --release --split-per-abi`.

## iOS

The repository has no `ios/` runner yet. Once it exists (`flutter create --platforms=ios .`), on macOS:

```bash
flutter build ipa --release \
  --obfuscate --split-debug-info=build/symbols/ios \
  --dart-define=API_BASE_URL=https://api.killzone.ir/api/v1 \
  --dart-define=PINNING_ENABLED=true \
  --dart-define=API_PINS=sha256/<LIVE_PIN>,sha256/<BACKUP_PIN>
```

## Symbols

- `build/symbols/` is under the git-ignored `build/` directory. Archive it per release (with the version and commit) and never ship it.
- Read an obfuscated stack trace:

  ```bash
  flutter symbolize -i crash.txt -d build/symbols/android/app.android-arm64.symbols
  ```

## What obfuscation does not change

- `--dart-define` keys (`API_BASE_URL`, `APP_VERSION`, `PINNING_ENABLED`, `API_PINS`, `API_PINNED_HOSTS`, `BLOCK_PROXY`) are compile-time string literals and keep working.
- JSON field names, API paths, header names (`X-Device-Id`, `Idempotency-Key`, `Authorization`), secure-storage keys (`kz.*`) and the method channel name `ir.killzone/network_security` are string literals and are not renamed, so the wire format is unchanged.
- The request layer uses no `dart:mirrors`, reflection, `runtimeType` names or `Symbol` lookups. The one value that used to come from a Dart name, the upload `purpose` (`UploadPurpose.name`), now comes from an explicit string (`UploadPurpose.wire`: `receipt`, `ticket`), so it does not depend on how the compiler treats enum names.
- Obfuscation only makes reverse engineering harder. Secrets must never be compiled into the app; the pins in `API_PINS` are public-key hashes, not secrets.
