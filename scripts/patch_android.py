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
    s = s.replace('android:label="gitswift"', 'android:label="GitSwift"')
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
    open(gradle, "w").write(g)
