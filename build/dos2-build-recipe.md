# دوس (dos2) APK build recipe

Package `com.ghayar.dos2`. Every build must use the same signing key or phones will
refuse to install it over the previous one.

## What a build needs

| Thing | Where it lives |
| --- | --- |
| Keystore | `dos2-release.jks` (attached to this message, and at `/workspace/rebuild/dos2-release.jks`) |
| Keystore + key password | Vault entry: **Dos2 APK signing keystore (dos2-release.jks, package com.ghayar.dos2)**. In an agent sandbox it materialises at `/home/sandbox/.vault/dos2-apk-signing-keystore-dos2-release-jks-package-com-ghaya-6eef17/password`. Never print it or paste it into a message. |
| Cert it must produce | SHA-256 `b3a7563ff3598d9f5be551b2e8ccbbba3e356463eb45e29108915ac8e8d33e0b`, DN `CN=Dos, O=Ghayar, C=EG` |
| Android toolchain | `/workspace/tools/android-14/` (`aapt2`, `d8`, `zipalign`, `apksigner`) |
| android.jar (API 34) | `/workspace/rebuild/android-34/android.jar` |
| Java compiler | `ecj.jar` at `/workspace/rebuild/ecj.jar`, run with plain `java` |
| Web assets | `/workspace/rebuild/assets/www/` — copy the live `index.html` in before building |
| Build script | `build11.sh` (attached); copy it to `buildNN.sh` and bump the number |

## Steps (build11.sh does all of this)

1. `aapt2 compile --dir res -o outNN/res.zip`
2. `aapt2 link -o outNN/base.apk -I android.jar --manifest AndroidManifest.xml -R outNN/res.zip --auto-add-overlay --java outNN/gen`
3. `java -jar ecj.jar -source 8 -target 8 -nowarn -bootclasspath android.jar -d outNN/classes @sources.txt`
4. `d8 --lib android.jar --min-api 21 --output outNN/dex @classes.txt`
5. Assemble the zip by hand: everything deflated **except `resources.arsc`, which must be STORED**
6. `zipalign -p -f 4 unsigned.apk aligned.apk`
7. `apksigner sign --ks dos2-release.jks --ks-pass pass:PW --key-pass pass:PW --v1 true --v2 true --v3 true --out dos2_vNN.apk aligned.apk`

Before building, bump `android:versionCode` in `AndroidManifest.xml`. Android refuses a
build whose versionCode is not higher than the installed one. v11 is the current one.

## Checks that must pass before the APK is handed over

- `apksigner verify -v` shows v1, v2 and v3 true.
- `zipalign -c -p 4` passes.
- `unzip -v` shows `resources.arsc` as **Stored**. If apksigner recompressed it the app
  fails on Android 14 with "Parsing failed" — rebuild and check again.
- `apksigner verify --print-certs` shows the SHA-256 above.
- `aapt2 dump badging` shows the right package and versionCode.

## Builds so far

| Build | versionCode | versionName | md5 | state |
| --- | --- | --- | --- | --- |
| dos2_v10.apk | 10 | 1.6-maps | af24880431edac116ae045ab2470eef8 | built, never published |
| dos2_v11.apk | 11 | 1.7-garage | c601c87b13550126cdbe08cc511304cd | built 2027-01-02, held unpublished, 3,180,878 bytes |

## Publishing (only on Rayan's go-ahead)

1. `cp dos2_vNN.apk /workspace/site/dos2.apk` and `/workspace/site/dos.apk`
2. Surge publish the site folder to `ghayar3d.surge.sh`
3. Commit `dos.apk` to the repo `Ryan-creator525/ghayar` (GitHub Pages serves `dos.apk`, not `dos2.apk`)
