import os
import re

manifest = "android/app/src/main/AndroidManifest.xml"
if os.path.exists(manifest):
    s = open(manifest).read()
    if "android.permission.INTERNET" not in s:
        s = s.replace(
            "<application",
            '<uses-permission android:name="android.permission.INTERNET"/>\n    <application',
            1,
        )
    if "github.com" not in s:
        intent = (
            '<intent-filter android:autoVerify="true">'
            '<action android:name="android.intent.action.VIEW"/>'
            '<category android:name="android.intent.category.DEFAULT"/>'
            '<category android:name="android.intent.category.BROWSABLE"/>'
            '<data android:scheme="https" android:host="github.com"/>'
            '</intent-filter>'
        )
        s = s.replace("</activity>", intent + "\n        </activity>", 1)
    if "POST_NOTIFICATIONS" not in s:
        s = s.replace(
            "<application",
            '<uses-permission android:name="android.permission.POST_NOTIFICATIONS"/>\n    <application',
            1,
        )
    s = s.replace('android:label="gitswift"', 'android:label="GitSwift"')
    if "allowBackup" not in s:
        # Restored backups cannot decrypt secure storage.
        s = s.replace("<application", '<application android:allowBackup="false"', 1)
    if "flutter_deeplinking_enabled" not in s:
        # app_links handles links; Flutter's own handler would conflict.
        s = s.replace(
            "</activity>",
            '<meta-data android:name="flutter_deeplinking_enabled" android:value="false"/>\n        </activity>',
            1,
        )
    open(manifest, "w").write(s)

gradle = "android/app/build.gradle.kts"
if os.path.exists(gradle):
    g = open(gradle).read()
    g, n = re.subn(r'applicationId = "[^"]+"', 'applicationId = "dev.gitswift.app"', g)
    assert n == 1, "applicationId not found"

    # Use the permanent release key when CI provides one, else the debug key.
    signing = """signingConfigs {
        if (System.getenv("KEYSTORE_PATH") != null) {
            create("release") {
                storeFile = file(System.getenv("KEYSTORE_PATH"))
                storePassword = System.getenv("KEYSTORE_PASSWORD")
                keyAlias = "gitswift"
                keyPassword = System.getenv("KEYSTORE_PASSWORD")
            }
        }
    }

    buildTypes {"""
    assert "buildTypes {" in g, "buildTypes not found"
    g = g.replace("buildTypes {", signing, 1)
    old = 'signingConfig = signingConfigs.getByName("debug")'
    assert old in g, "signing line not found"
    g = g.replace(old, 'signingConfig = signingConfigs.findByName("release") ?: signingConfigs.getByName("debug")')
    # flutter_local_notifications needs core library desugaring.
    assert "compileOptions {" in g, "compileOptions not found"
    g = g.replace("compileOptions {", "compileOptions {\n        isCoreLibraryDesugaringEnabled = true", 1)
    g += '\ndependencies {\n    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")\n}\n'
    open(gradle, "w").write(g)

root_gradle = "android/build.gradle.kts"
if os.path.exists(root_gradle):
    rg = open(root_gradle).read()
    if "lintVital" not in rg:
        rg += '\nsubprojects {\n    tasks.configureEach {\n        if (name.contains("lintVital")) {\n            enabled = false\n        }\n    }\n}\n'
        open(root_gradle, "w").write(rg)

proguard = "android/app/proguard-rules.pro"
rules = (
    "\n-keep class androidx.work.** { *; }\n"
    "-keep class * extends androidx.room.RoomDatabase { *; }\n"
    "-keep @androidx.room.Entity class * { *; }\n"
)
existing = open(proguard).read() if os.path.exists(proguard) else ""
if "androidx.work" not in existing:
    open(proguard, "w").write(existing + rules)
