# Client security

This page covers the transport and storage hardening in the app. None of it changes the API: requests and responses are byte-for-byte the same as before, and no request body is encrypted at the application layer (that would need backend support).

## 1. TLS public-key pinning

Code: `lib/core/network/certificate_pinning.dart`, wired in `ApiClient` (`lib/core/network/api_client.dart`), `pinningConfigProvider` (`lib/app/providers.dart`) and `main.dart`.

**Pinning is off by default.** It turns on only when the build passes `PINNING_ENABLED=true` **and** at least one valid pin in `API_PINS`. With no usable pin the app uses the platform's normal certificate validation, exactly as before, so a build without a pin can never be bricked by this code.

| `--dart-define` key | Default | Meaning |
|---|---|---|
| `PINNING_ENABLED` | `false` | Master switch. |
| `API_PINS` | empty | Comma separated base64 SHA-256 hashes of the server's SubjectPublicKeyInfo. `sha256/` prefix optional. |
| `API_PINNED_HOSTS` | host of `API_BASE_URL` | Comma separated hosts the pins apply to. |
| `BLOCK_PROXY` | `true` | While pinning is active, refuse to call a pinned host when a proxy is configured (see section 2). |

These key names are compile-time strings and are not affected by `--obfuscate`; keep them spelled exactly as above.

How it behaves when active:

- A pinned host must pass the normal chain + hostname check **and** present a leaf key whose SPKI SHA-256 is in `API_PINS`. A pin never lets an untrusted chain through: the `badCertificateCallback` rejects every certificate the platform has already refused.
- The key is checked right after the TLS handshake, in the `HttpClient.connectionFactory`, before any header, token or body is written. On mismatch the socket is destroyed and the user sees `ErrorMessages.insecureConnection` ("اتصال امن به سرور برقرار نشد."). Dio's `validateCertificate` re-checks the leaf on every response as a second layer.
- Pinned hosts must use `https`; a pinned host over `http` is refused.
- Pinned hosts are always connected to directly, never through a proxy.
- `main.dart` installs `PinningHttpOverrides`, so every `dart:io` `HttpClient` (network images, private ticket attachments) is pinned too, not only the API client. Hosts not listed in `API_PINNED_HOSTS` keep normal behaviour.

### Getting the production pin

Run against the production API host (replace the host):

```bash
HOST=api.killzone.ir
openssl s_client -connect "$HOST:443" -servername "$HOST" </dev/null 2>/dev/null \
  | openssl x509 -pubkey -noout \
  | openssl pkey -pubin -outform der \
  | openssl dgst -sha256 -binary | base64
```

Or from the certificate / key files on the server:

```bash
openssl x509 -in fullchain.pem -pubkey -noout | openssl pkey -pubin -outform der | openssl dgst -sha256 -binary | base64
openssl pkey -in privkey.pem -pubout -outform der | openssl dgst -sha256 -binary | base64
```

The app pins the **leaf** certificate's public key. Always ship **two** pins: the live key and a backup key that is generated now, stored offline, and used for the next certificate. Renewing a certificate with the same key (`certbot renew --reuse-key`, or a CSR from the same private key) keeps the pin valid; changing the key without the backup pin in the shipped app will make every installed copy fail to connect until users update.

Create the backup key and its pin:

```bash
openssl ecparam -name prime256v1 -genkey -noout -out backup-key.pem   # keep offline
openssl pkey -in backup-key.pem -pubout -outform der | openssl dgst -sha256 -binary | base64
```

### Building with the pin

```bash
flutter build appbundle --release --obfuscate --split-debug-info=build/symbols \
  --dart-define=API_BASE_URL=https://api.killzone.ir/api/v1 \
  --dart-define=PINNING_ENABLED=true \
  --dart-define=API_PINS=sha256/<LIVE_PIN>,sha256/<BACKUP_PIN>
```

or `API_BASE_URL=... API_PINS=<LIVE_PIN>,<BACKUP_PIN> tool/build_release.sh appbundle`.

Check it: install the build, then point the device at a proxy such as mitmproxy (with its CA installed). Requests must fail with the Persian error and the proxy must see no API request.

## 2. Proxy / interception detection

Code: `lib/core/network/proxy_detection.dart`, Android side in `android/app/src/main/kotlin/ir/killzone/killzone/MainActivity.kt`.

`SecureTransportInterceptor` runs first on every API request. When pinning is active and `BLOCK_PROXY` is not `false`, it asks `SystemProxyDetector`:

- the `http_proxy` / `https_proxy` environment (`HttpClient.findProxyFromEnvironment`), and
- on Android, the system / Wi-Fi proxy (`ConnectivityManager.getDefaultProxy()`, including PAC, and the `http(s).proxyHost` JVM properties) through the `ir.killzone/network_security` method channel.

If a proxy is found, the request is not sent and fails with `ErrorMessages.proxyDetected` ("اتصال شما از طریق پروکسی یا ابزار شنود عبور می‌کند و امن نیست. …").

With pinning off (the default, and every dev build without `API_PINS`), the check does nothing, so debugging through Charles or mitmproxy keeps working. A pinned build can also allow it with `--dart-define=BLOCK_PROXY=false`; the pin itself still rejects any interception certificate.

iOS has no runner in this repository yet, so there only the environment check applies; add a matching `ir.killzone/network_security` handler (`CFNetworkCopySystemProxySettings`) when the iOS runner is created.

## 3. Data at rest

Code: `lib/core/storage/session_store.dart`, `lib/core/storage/encrypted_cache.dart`.

- Access token, refresh token, session id, expiry and the device id live only in `flutter_secure_storage`, now with explicit hardened options (`kSecureStorage`):
  - Android: AES-256-GCM with a key wrapped by the hardware-backed Android Keystore (flutter_secure_storage 10+ replaced the deprecated Jetpack `EncryptedSharedPreferences` with this scheme), `migrateWithBackup: false`, `resetOnError: true`.
  - iOS: Keychain, `first_unlock_this_device` (readable after the first unlock so background refresh works, never synced or restored to another device). Items saved by older builds under the default level are still read.
- Profile, wallet and ticket data are held in memory only (Riverpod); nothing sensitive is written to a plain file or preferences.
- Private files (ticket attachments, deposit receipts) are no longer put in the on-disk image cache: `PrivateFileImage` loads them into the in-memory image cache only. Public images (avatars, banners) still use the disk cache.
- `EncryptedCache` is the required path for any future cache outside secure storage: AES-256-GCM, a fresh nonce per value, the slot name bound as associated data, and a random 256-bit key kept only in secure storage. Tampered, moved or plaintext values read back as `null` and are deleted.

## 4. Obfuscation

See [BUILD_RELEASE.md](BUILD_RELEASE.md).
