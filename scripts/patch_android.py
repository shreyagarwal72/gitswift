import os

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
    g = g.replace('applicationId = "dev.gitswift.gitswift"', 'applicationId = "dev.gitswift.app"')
    open(gradle, "w").write(g)
