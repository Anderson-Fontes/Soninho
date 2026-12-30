import pathlib as p
g=p.Path('android/app/build.gradle'); s=g.read_text()
s=s.replace('compileOptions {','compileOptions {\n        coreLibraryDesugaringEnabled true',1)
g.write_text(s+"\ndependencies { coreLibraryDesugaring 'com.android.tools:desugar_jdk_libs:2.1.4' }\n")
p.Path('android/app/proguard-rules.pro').write_text('-keepattributes Signature\n-keep class com.dexterous.** { *; }\n-keep class com.google.gson.** { *; }\n')
m=p.Path('android/app/src/main/AndroidManifest.xml'); s=m.read_text()
perm=''.join(f'<uses-permission android:name="android.permission.{n}"/>\n' for n in ['POST_NOTIFICATIONS','RECEIVE_BOOT_COMPLETED','USE_EXACT_ALARM','SCHEDULE_EXACT_ALARM'])
pkg='com.dexterous.flutterlocalnotifications.'
rec=f'<receiver android:exported="false" android:name="{pkg}ScheduledNotificationReceiver"/>\n<receiver android:exported="false" android:name="{pkg}ScheduledNotificationBootReceiver"><intent-filter><action android:name="android.intent.action.BOOT_COMPLETED"/><action android:name="android.intent.action.MY_PACKAGE_REPLACED"/></intent-filter></receiver>\n'
s=s.replace('<application',perm+'<application',1).replace('</application>',rec+'</application>').replace('android:label="soninho"','android:label="Soninho"')
m.write_text(s)
