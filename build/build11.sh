#!/bin/bash
set -e
cd /workspace/rebuild
AAPT=/workspace/tools/android-14/aapt2
D8=/workspace/tools/android-14/d8
ZIPALIGN=/workspace/tools/android-14/zipalign
APKSIGNER=/workspace/tools/android-14/apksigner
AJAR=/workspace/rebuild/android-34/android.jar
KS=/workspace/rebuild/dos2-release.jks
KP=$(cat /home/sandbox/.vault/dos2-apk-signing-keystore-dos2-release-jks-package-com-ghaya-6eef17/password)

rm -rf out11 && mkdir -p out11/gen out11/classes out11/dex

# resources
$AAPT compile --dir res -o out11/res.zip
$AAPT link -o out11/base.apk -I "$AJAR" --manifest AndroidManifest.xml -R out11/res.zip \
  --auto-add-overlay --java out11/gen

# java
find src out11/gen -name '*.java' > out11/sources.txt
java -jar ecj.jar -source 8 -target 8 -nowarn -bootclasspath "$AJAR" -d out11/classes @out11/sources.txt

# dex
find out11/classes -name '*.class' > out11/classes.txt
$D8 --lib "$AJAR" --min-api 21 --output out11/dex @out11/classes.txt

# assemble: resources.arsc stored, everything else deflated
python3 - <<'PY'
import zipfile, os
base = 'out11/base.apk'
dst = 'out11/unsigned.apk'
with zipfile.ZipFile(base) as zin, zipfile.ZipFile(dst, 'w') as zout:
    for it in zin.infolist():
        data = zin.read(it.filename)
        comp = zipfile.ZIP_STORED if it.filename == 'resources.arsc' else zipfile.ZIP_DEFLATED
        zi = zipfile.ZipInfo(it.filename, date_time=it.date_time)
        zi.compress_type = comp
        zi.external_attr = it.external_attr
        zout.writestr(zi, data)
    # web assets
    for root, dirs, files in os.walk('assets'):
        for f in files:
            p = os.path.join(root, f)
            arc = os.path.relpath(p, 'assets')
            zi = zipfile.ZipInfo(arc, date_time=(2027,1,1,12,0,0))
            zi.compress_type = zipfile.ZIP_DEFLATED
            with open(p, 'rb') as fh:
                zout.writestr(zi, fh.read())
    # dex
    with open('out11/dex/classes.dex','rb') as fh:
        zi = zipfile.ZipInfo('classes.dex', date_time=(2027,1,1,12,0,0))
        zi.compress_type = zipfile.ZIP_DEFLATED
        zout.writestr(zi, fh.read())
print('assembled', os.path.getsize(dst))
PY

$ZIPALIGN -p -f 4 out11/unsigned.apk out11/aligned.apk
$APKSIGNER sign --ks "$KS" --ks-pass "pass:$KP" --key-pass "pass:$KP" \
  --v1-signing-enabled true --v2-signing-enabled true --v3-signing-enabled true \
  --out /workspace/rebuild/dos2_v11.apk out11/aligned.apk
rm -f /workspace/rebuild/dos2_v11.apk.idsig
echo "--- verify ---"
$APKSIGNER verify -v /workspace/rebuild/dos2_v11.apk | head -8
$ZIPALIGN -c -p 4 /workspace/rebuild/dos2_v11.apk && echo ZIPALIGN_OK
unzip -v /workspace/rebuild/dos2_v11.apk | grep -E 'resources.arsc|classes.dex' | head -4
$AAPT dump badging /workspace/rebuild/dos2_v11.apk | head -3
md5sum /workspace/rebuild/dos2_v11.apk
ls -l /workspace/rebuild/dos2_v11.apk
