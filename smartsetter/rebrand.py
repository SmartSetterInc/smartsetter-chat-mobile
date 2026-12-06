#!/usr/bin/env python3
"""Applies the SmartSetter Chat identity to a mattermost-mobile checkout (idempotent).

Run from the repo root after merging an upstream release:
    python3 smartsetter/rebrand.py && python3 smartsetter/make-assets.py
It changes only ids, names, URL schemes and Apple team ids. Code changes (locked server,
Google sign-in, push platform ids) live in normal commits and are merged like any other code.
"""
import os
import re

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

APP_NAME = 'SmartSetter Chat'
BUNDLE_ID = 'io.smartsetter.chat'            # iOS bundle id and Android applicationId
APP_GROUP = 'group.io.smartsetter.chat'
APP_SCHEME = 'smartsetterchat'               # deep links: smartsetterchat://
AUTH_SCHEME = 'smartsetterchat-auth'         # SSO callback: smartsetterchat-auth://callback


def edit(path, pairs, regex=False):
    full = os.path.join(ROOT, path)
    text = open(full, encoding='utf-8').read()
    new = text
    for old, rep in pairs:
        new = re.sub(old, rep, new) if regex else new.replace(old, rep)
    if new != text:
        open(full, 'w', encoding='utf-8').write(new)
        print('updated', path)


# ---------- Android ----------
edit('android/app/build.gradle', [(r'applicationId "[^"]+"', f'applicationId "{BUNDLE_ID}"')], regex=True)
edit('android/app/src/main/res/values/strings.xml',
     [(r'<string name="app_name">[^<]*</string>', f'<string name="app_name">{APP_NAME}</string>')], regex=True)
edit('android/app/src/main/AndroidManifest.xml', [
    ('android:scheme="mattermost"', f'android:scheme="{APP_SCHEME}"'),
    ('android:scheme="mmauthbeta"', f'android:scheme="{AUTH_SCHEME}"'),
    ('android:scheme="mmauth"', f'android:scheme="{AUTH_SCHEME}"'),
])

# ---------- iOS ----------
pbx = 'ios/Mattermost.xcodeproj/project.pbxproj'
edit(pbx, [
    ('com.mattermost.rnbeta', BUNDLE_ID),         # also .MattermostShare and .NotificationService
    ('DEVELOPMENT_TEAM = UQ8HT4Q2XM;', 'DEVELOPMENT_TEAM = "";'),  # Mattermost's Apple team
    ('DevelopmentTeam = UQ8HT4Q2XM;', 'DevelopmentTeam = "";'),
])
for plist in ('ios/Mattermost/Info.plist', 'ios/MattermostShare/Info.plist', 'ios/NotificationService/Info.plist'):
    edit(plist, [('group.com.mattermost.rnbeta', APP_GROUP), ('com.mattermost.rnbeta', BUNDLE_ID)])
edit('ios/Mattermost/Info.plist', [
    (r'(<key>CFBundleDisplayName</key>\s*<string>)[^<]*(</string>)', rf'\g<1>{APP_NAME}\g<2>'),
    (r'<string>mattermost</string>(\s*)<string>mmauth(beta)?</string>',
     rf'<string>{APP_SCHEME}</string>\g<1><string>{AUTH_SCHEME}</string>'),
], regex=True)
# Permission prompts say "$(PRODUCT_NAME)" (= the Xcode target "Mattermost"); name the app instead.
edit('ios/Mattermost/Info.plist', [('$(PRODUCT_NAME)', APP_NAME)])
edit('ios/MattermostShare/Info.plist', [
    (r'(<key>CFBundleDisplayName</key>\s*<string>)[^<]*(</string>)', rf'\g<1>{APP_NAME}\g<2>'),
], regex=True)
for ent in ('ios/Mattermost/Mattermost.entitlements', 'ios/MattermostShare/MattermostShare.entitlements',
            'ios/NotificationService/NotificationService.entitlements'):
    edit(ent, [('group.com.mattermost.rnbeta', APP_GROUP), ('com.mattermost.rnbeta', BUNDLE_ID)])

print('rebrand done')
