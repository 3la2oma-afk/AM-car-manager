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
m = m.replace("<application", '<application\n'
              '        android:fullBackupContent="@xml/backup_rules"\n'
              '        android:dataExtractionRules="@xml/data_extraction_rules"', 1)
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
    'tools:keep="@mipmap/ic_launcher,@drawable/ic_stat_am"/>\n')

# White notification icon; a launcher icon shows as a blank square.
drawable = Path("android/app/src/main/res/drawable")
drawable.mkdir(parents=True, exist_ok=True)
(drawable / "ic_stat_am.xml").write_text(
    '<vector xmlns:android="http://schemas.android.com/apk/res/android" '
    'android:width="24dp" android:height="24dp" '
    'android:viewportWidth="24" android:viewportHeight="24">\n'
    '  <path android:fillColor="#FFFFFFFF" android:pathData="M5,11l1.5,-4.5'
    'C6.7,5.9 7.3,5.5 8,5.5h8c0.7,0 1.3,0.4 1.5,1L19,11c0.6,0.2 1,0.8 1,1.5'
    'V18h-2.5v-2h-11v2H4v-5.5C4,11.8 4.4,11.2 5,11zM7,10.5h10L15.8,7H8.2z"/>\n'
    '</vector>\n')

# Do not restore the list of scheduled alarms from an Android backup: the
# alarms themselves are not restored, so they must be scheduled again.
xml = Path("android/app/src/main/res/xml")
xml.mkdir(parents=True, exist_ok=True)
skip = '<exclude domain="sharedpref" path="scheduled_notifications.xml"/>'
(xml / "backup_rules.xml").write_text(
    f'<full-backup-content>{skip}</full-backup-content>\n')
(xml / "data_extraction_rules.xml").write_text(
    f'<data-extraction-rules><cloud-backup>{skip}</cloud-backup>'
    f'<device-transfer>{skip}</device-transfer></data-extraction-rules>\n')
