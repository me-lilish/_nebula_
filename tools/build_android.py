"""
Builds the Android app (.apk) of the game: the real LOVE game, running on
LOVE's official native Android engine (love-android 11.5, C++/OpenGL ES).
The game code, art, sound and saves are exactly the same as on the PC.

    python tools/build_android.py <output.apk>

Needs (see README "Android app"):
  - Java (JDK 17+)
  - Android SDK build-tools 34 (zipalign, apksigner)
  - love-11.5-android-embed-norecording.apk  (github.com/love2d/love-android)
  - apktool 3.x jar                           (github.com/iBotPeaches/Apktool)
Paths come from environment variables (defaults: C:\\Users\\<you>\\tools\\android):
  LOVE_ANDROID_APK, APKTOOL_JAR, ANDROID_BUILD_TOOLS, NEBULA_KEYSTORE

Steps:
1. Packs main.lua, conf.lua, src/ and assets/ into game.love (as the web build)
2. Unpacks LOVE's Android app, puts game.love inside, renames it
   ("Junior Astronaut", its own app id), uses the game icon and removes
   permissions the game never uses (internet, microphone, bluetooth, storage)
3. Rebuilds, aligns and signs it. The signing key is created on first use;
   keep it safe: app stores only accept updates signed with the same key.
"""
import os
import re
import shutil
import subprocess
import sys
import tempfile
import zipfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TOOLS = os.path.join(os.path.expanduser("~"), "tools", "android")
LOVE_APK = os.environ.get("LOVE_ANDROID_APK", os.path.join(TOOLS, "dl_love", "love-11.5-android-embed-norecording.apk"))
APKTOOL = os.environ.get("APKTOOL_JAR", os.path.join(TOOLS, "dl_apktool", "apktool_3.0.3.jar"))
BUILD_TOOLS = os.environ.get("ANDROID_BUILD_TOOLS", os.path.join(TOOLS, "sdk", "build-tools", "34.0.0"))
KEYSTORE = os.environ.get("NEBULA_KEYSTORE", os.path.join(TOOLS, "nebula-test.jks"))

APP_ID = "com.nebula.juniorastronaut"
APP_NAME = "Junior Astronaut"
VERSION_NAME = "1.1"
VERSION_CODE = "2"
INCLUDE = ["main.lua", "conf.lua", "src", "assets"]
# permissions LOVE asks for that this game never uses (a children's game:
# no internet, no microphone, no bluetooth, no shared storage)
DROP_PERMISSIONS = ["INTERNET", "RECORD_AUDIO", "BLUETOOTH", "WRITE_EXTERNAL_STORAGE"]
ICON_SIZES = {"mdpi": 48, "hdpi": 72, "xhdpi": 96, "xxhdpi": 144, "xxxhdpi": 192}


def run(cmd):
    print("  >", " ".join(os.path.basename(c) if i == 0 else c for i, c in enumerate(cmd)))
    subprocess.run(cmd, check=True)


def tool(name):
    for ext in ("", ".exe", ".bat"):
        p = os.path.join(BUILD_TOOLS, name + ext)
        if os.path.exists(p):
            return p
    sys.exit(f"missing {name} in {BUILD_TOOLS}")


def pack_game(path):
    with zipfile.ZipFile(path, "w", zipfile.ZIP_DEFLATED) as z:
        for item in INCLUDE:
            full = os.path.join(ROOT, item)
            if os.path.isfile(full):
                z.write(full, item)
                continue
            for base, _, files in os.walk(full):
                for f in files:
                    p = os.path.join(base, f)
                    z.write(p, os.path.relpath(p, ROOT).replace(os.sep, "/"))
    print(f"game.love {os.path.getsize(path) / 1e6:.1f} MB")


def patch_manifest(path):
    s = open(path, encoding="utf-8").read()
    for perm in DROP_PERMISSIONS:
        s = re.sub(r'\s*<uses-permission[^>]*android\.permission\.%s"/>' % perm, "", s)
    s = s.replace('android:label="LÖVE for Android"', f'android:label="{APP_NAME}"')
    # LOVE's own ids would clash with any other LOVE game on the phone
    s = s.replace("org.love2d.android.androidx-startup", APP_ID + ".androidx-startup")
    s = s.replace("org.love2d.android.DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION", APP_ID + ".DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION")
    # the app's own id (the activity keeps its full class name, so the
    # engine code itself is untouched)
    s = s.replace('package="org.love2d.android"', f'package="{APP_ID}"')
    assert APP_NAME in s and "RECORD_AUDIO" not in s and f'package="{APP_ID}"' in s
    assert 'android:name="org.love2d.android.GameActivity"' in s
    open(path, "w", encoding="utf-8").write(s)


def patch_apktool_yml(path):
    s = open(path, encoding="utf-8").read()
    s = re.sub(r"versionCode: .*", f"versionCode: {VERSION_CODE}", s)
    s = re.sub(r"versionName: .*", f"versionName: {VERSION_NAME}", s)
    open(path, "w", encoding="utf-8").write(s)


def patch_icons(res):
    from PIL import Image
    icon = Image.open(os.path.join(ROOT, "assets", "icon.png")).convert("RGBA")
    for dpi, size in ICON_SIZES.items():
        target = os.path.join(res, f"drawable-{dpi}", "love.png")
        if os.path.exists(target):
            icon.resize((size, size), Image.LANCZOS).save(target)


def ensure_keystore():
    if os.path.exists(KEYSTORE):
        return
    print("creating signing key", KEYSTORE)
    run(["keytool", "-genkeypair", "-keystore", KEYSTORE, "-alias", "nebula", "-keyalg", "RSA",
         "-keysize", "2048", "-validity", "10000", "-storepass:env", "NEBULA_KEY_PASS",
         "-keypass:env", "NEBULA_KEY_PASS", "-dname", "CN=Junior Astronaut, O=Nebula"])


def main():
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    out = os.path.abspath(sys.argv[1])
    os.environ.setdefault("NEBULA_KEY_PASS", "nebula-debug-key")
    work = tempfile.mkdtemp(prefix="nebula_android_")
    try:
        dec = os.path.join(work, "app")
        run(["java", "-jar", APKTOOL, "d", "-f", "-q", "-o", dec, LOVE_APK])
        os.makedirs(os.path.join(dec, "assets"), exist_ok=True)
        pack_game(os.path.join(dec, "assets", "game.love"))
        patch_manifest(os.path.join(dec, "AndroidManifest.xml"))
        patch_apktool_yml(os.path.join(dec, "apktool.yml"))
        patch_icons(os.path.join(dec, "res"))
        unsigned = os.path.join(work, "unsigned.apk")
        aligned = os.path.join(work, "aligned.apk")
        run(["java", "-jar", APKTOOL, "b", "-q", "-o", unsigned, dec])
        run([tool("zipalign"), "-f", "-p", "4", unsigned, aligned])
        ensure_keystore()
        run([tool("apksigner"), "sign", "--ks", KEYSTORE, "--ks-key-alias", "nebula",
             "--ks-pass", "env:NEBULA_KEY_PASS", "--key-pass", "env:NEBULA_KEY_PASS", "--out", out, aligned])
        run([tool("apksigner"), "verify", out])
        print(f"built {out} ({os.path.getsize(out) / 1e6:.1f} MB)")
    finally:
        shutil.rmtree(work, ignore_errors=True)


if __name__ == "__main__":
    main()
