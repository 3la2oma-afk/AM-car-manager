"""Android settings required by flutter_local_notifications."""
from pathlib import Path

gradle = Path("android/app/build.gradle.kts")
s = gradle.read_text()
if "compileOptions {" not in s:
    raise SystemExit("compileOptions not found")
s = s.replace("compileOptions {",
              "compileOptions {\n        isCoreLibraryDesugaringEnabled = true", 1)
s += ('\ndependencies {\n    coreLibraryDesugaring('
      '"com.android.tools:desugar_jdk_libs:2.1.4")\n}\n')
gradle.write_text(s)

manifest = Path("android/app/src/main/AndroidManifest.xml")
m = manifest.read_text()
if "<application" not in m or "</application>" not in m:
    raise SystemExit("Unexpected AndroidManifest.xml")
m = m.replace("<application", """<uses-permission android:name="android.permission.POST_NOTIFICATIONS"/>
    <uses-permission android:name="android.permission.RECEIVE_BOOT_COMPLETED"/>
    <application""", 1)
pkg = "com.dexterous.flutterlocalnotifications"
m = m.replace("</application>", f"""    <receiver android:exported="false" android:name="{pkg}.ScheduledNotificationReceiver"/>
        <receiver android:exported="false" android:name="{pkg}.ScheduledNotificationBootReceiver">
            <intent-filter>
                <action android:name="android.intent.action.BOOT_COMPLETED"/>
                <action android:name="android.intent.action.MY_PACKAGE_REPLACED"/>
            </intent-filter>
        </receiver>
    </application>""")
manifest.write_text(m)

# Keep R8 from breaking saved notifications, and keep the icon used by name.
Path("android/app/proguard-rules.pro").write_text("""-keep class com.dexterous.** { *; }
-keepattributes Signature
-keep class com.google.gson.reflect.TypeToken { *; }
-keep class * extends com.google.gson.reflect.TypeToken
""")
raw = Path("android/app/src/main/res/raw")
raw.mkdir(parents=True, exist_ok=True)
(raw / "keep.xml").write_text(
    '<?xml version="1.0" encoding="utf-8"?>\n'
    '<resources xmlns:tools="http://schemas.android.com/tools" '
    'tools:keep="@mipmap/ic_launcher"/>\n')
