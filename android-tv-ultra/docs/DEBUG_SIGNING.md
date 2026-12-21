# Android TV Debug signing

- Keystore: `android-tv-ultra/app/debug.keystore`
- Store password: `android`
- Key alias: `androiddebugkey`
- Key password: `android`
- Key algorithm: RSA 2048
- Validity: 10,000 days
- Certificate SHA-256: `99:DA:9D:55:22:5D:35:48:98:A3:09:97:88:F9:AB:18:6E:86:43:30:13:69:8B:03:D5:CE:1A:EA:AE:0C:F6:25`

The manual Debug workflow runs `apksigner verify --print-certs` and compares the APK certificate fingerprint with this keystore before uploading the APK. No APK has been built in this task, so APK signature verification remains pending until the user authorizes a Debug build.
