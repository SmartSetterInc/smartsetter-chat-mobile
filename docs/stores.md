# SmartSetter Chat on the App Store and Google Play

Steps for Karim to publish the phone apps (iPhone/iPad and Android). Company: **SmartSetter Inc**,
Canada, D-U-N-S **204336119**, 5 Eagle Lane, Cambridge, ON. App id on both stores:
**io.smartsetter.chat**. Nothing has been submitted to any store yet.

## Status

| Part | State |
| --- | --- |
| Branded app (name, icons, splash, locked to chat.smartsetter.io, Continue with Google) | Built on CI. Android emulator and iPhone simulator screenshots in each run (artifacts `screenshots-android`, `screenshots-ios`). |
| Android release AAB + APK | Built on CI (artifact `android`), signed with our **upload key** (already in GitHub secrets, see Google step 4). |
| iOS simulator build | Built on CI (artifact `ios-simulator`). |
| Signed iOS build (.ipa), TestFlight upload | Ready in CI, waits for the Apple secrets. |
| Google Play internal testing upload | Ready in CI, waits for the Play service account (and one manual first upload). |
| Push notifications | Our push proxy runs on the chat server and waits for the Apple APNs key and the Firebase service account. The chat server still sends to Mattermost's free service until our apps are live (cutover: `docs/mobile-push.md` in the smartsetter-chat repo). Builds made before `GOOGLE_SERVICES_JSON` exists have a placeholder Firebase file: Android push does not work in them. |

Run a build: GitHub -> SmartSetterInc/smartsetter-chat-mobile -> Actions -> **build** -> Run workflow
(tick "Upload ... to TestFlight" or "Upload the AAB to Google Play" only when you want an upload).
Store build numbers are 1000 + the run number, so they always go up.

## What Karim sends (checklist)

Never by email or chat: put files on the server with us, or paste secrets straight into
GitHub -> repo -> Settings -> Secrets and variables -> Actions.

Apple (after the membership is approved):

1. **Team ID** (10 characters, developer.apple.com -> Membership details). GitHub secret `APPLE_TEAM_ID`.
2. **APNs auth key**: the `.p8` file + its **Key ID**. Goes to the chat server only
   (`/opt/sschat/push-proxy/keys/apns.p8`, `APNS_KEY_ID` and `APPLE_TEAM_ID` in `/opt/sschat/.env`).
3. **App Store Connect API key** with **Admin** access: the `.p8` file, its **Key ID** and the
   **Issuer ID**. GitHub secrets `APPLE_API_KEY_P8_BASE64` (`base64 -i AuthKey_XXXX.p8 | pbcopy`),
   `APPLE_API_KEY_ID`, `APPLE_API_ISSUER_ID`. Same names as the desktop repo. A key with only
   "Developer" access (enough for desktop notarization) can't create the iOS signing certificate and
   profiles: make a second key with Admin access for this repo, or give the desktop key Admin.
4. The App Store Connect **app record** created (Apple step 5), and the App Review contact details.

Google:

5. **google-services.json** from Firebase (Android app `io.smartsetter.chat`). GitHub secret
   `GOOGLE_SERVICES_JSON` (paste the whole file).
6. **Firebase service account JSON** for sending pushes (FCM v1). Chat server only
   (`/opt/sschat/push-proxy/keys/fcm-service-account.json`).
7. **Play Console service account JSON** for CI uploads, with "Release manager" on the app. GitHub
   secret `PLAY_SERVICE_ACCOUNT_JSON`.
8. The Play Console app created and the first AAB uploaded by hand (Google step 3).

Already done by us: the Android **upload key** (`ANDROID_UPLOAD_KEYSTORE_BASE64`,
`ANDROID_UPLOAD_KEY_ALIAS`, `ANDROID_UPLOAD_KEY_PASSWORD` in GitHub; backup on the Hermes host
in `/root/.hermes/secrets/sschat-android-upload.*`). Upload key certificate SHA-256:
`14:71:87:72:DD:83:07:82:F1:40:33:ED:11:F5:D2:E1:85:55:F1:13:BB:D4:E9:BB:15:09:9E:71:72:DA:F8:F3`.

For App Review and the Play "App access" form we will create a **reviewer account**: a guest who
only sees the guests team (`smartsetter-guests`) and a welcome channel, with a password (Google
sign-in can't be used by reviewers). We send you its username and password when you are ready to
submit.

---

## Apple

**Dec 2026: SmartSetter Inc already has the Apple Developer account (Adam Alexander). Skip step 1; Adam
does steps 2-6 in that account (Account Holder for the Developer ID certificate and the first API access
request, Admin for the rest). The step-by-step PDF, listing text, screenshots and review notes are in
the Apple submission package (/root/sschat-apple-package on the Hermes host). The APNs key reaches the
server through the "APNs key handoff" workflow (encrypted), never by email or chat.**

### 1. Apple Developer Program, Organization ($99 USD a year)

1. developer.apple.com/programs/enroll -> Start your enrollment, signed in with the company Apple
   Account (use karim@smartsetter.io or admin@smartsetter.io, with two-factor on).
2. Entity type **Company / Organization**. Legal entity name exactly as on the D-U-N-S record:
   **SmartSetter Inc**, D-U-N-S **204336119**, headquarters 5 Eagle Lane, Cambridge, ON, website
   https://smartsetter.io, work email on @smartsetter.io.
3. You must be allowed to sign legal agreements for the company. Apple may phone to verify. If Apple
   says the D-U-N-S details don't match, fix them at Dun & Bradstreet first (it can take a few days).
4. Pay the annual fee (billed in CAD at Apple's local price). Approval usually takes 1 to 7 days.
5. The same membership is used for the Mac app signing (desktop repo, docs/mac-signing.md).

### 2. Team ID

developer.apple.com/account -> Membership details -> Team ID. Send it (not secret).

### 3. APNs key (push notifications)

1. developer.apple.com/account/resources/authkeys/add
2. Name `SmartSetter Chat push`, tick **Apple Push Notifications service (APNs)**, Configure ->
   environment **Sandbox & Production**, key restriction **Team Scoped (All Topics)** -> Save -> Continue
   -> Register.
3. **Download** `AuthKey_<KEYID>.p8` (only once) and note the **Key ID**.
4. Give us the file and the Key ID for the chat server (not GitHub). One key covers all our apps and
   never expires; you can have at most two.

### 4. App IDs (CI creates them, check after the first signed build)

The signed-IPA job signs automatically with the API key, which registers these if they don't exist.
To make them by hand instead: developer.apple.com -> Identifiers -> + -> App IDs -> App:

| Bundle id | Capabilities |
| --- | --- |
| `io.smartsetter.chat` | Push Notifications, App Groups (`group.io.smartsetter.chat`), iCloud (iCloud Documents, container `iCloud.io.smartsetter.chat`), Communication Notifications, Access Wi-Fi Information |
| `io.smartsetter.chat.MattermostShare` (share extension) | App Groups (`group.io.smartsetter.chat`), Access Wi-Fi Information |
| `io.smartsetter.chat.NotificationService` (notification service) | App Groups (`group.io.smartsetter.chat`) |

### 5. App Store Connect: the app record

appstoreconnect.apple.com -> Apps -> + -> New App:

- Platforms: **iOS**
- Name: **SmartSetter Chat** (if taken: "SmartSetter Chat for Teams")
- Primary language: English (U.S.) or English (Canada)
- Bundle ID: **io.smartsetter.chat**
- SKU: `smartsetter-chat-ios`
- User access: Full access

### 6. App Store Connect API key (for CI)

1. App Store Connect -> Users and Access -> **Integrations** -> App Store Connect API -> Team Keys
   (first time: Request Access, accept the terms).
2. Generate API Key: name `SmartSetter iOS CI`, access **Admin** (needed so the build can create the
   distribution certificate and the provisioning profiles by itself).
3. Download `AuthKey_<KEYID>.p8` (only once). Note the **Key ID** and the **Issuer ID** (at the top of
   the page).
4. GitHub -> SmartSetterInc/smartsetter-chat-mobile -> Settings -> Secrets and variables -> Actions ->
   New repository secret: `APPLE_API_KEY_P8_BASE64` (on a Mac: `base64 -i AuthKey_XXXX.p8 | pbcopy`,
   then paste), `APPLE_API_KEY_ID`, `APPLE_API_ISSUER_ID`, `APPLE_TEAM_ID`.
5. Run the workflow. The job "iOS signed IPA (App Store)" now runs and keeps the `.ipa` as artifact
   `ios-ipa`.

### 7. TestFlight

1. Run the workflow with **Upload the signed iOS build to TestFlight** ticked.
2. App Store Connect -> the app -> TestFlight. The build shows after Apple's processing (10 to 30
   minutes). Answer the export compliance question if asked (step 10).
3. **Internal testing**: add up to 100 people who have App Store Connect access; no review needed.
   **External testing** (anyone by email or public link, up to 10,000): the first build goes through
   Beta App Review (about a day). TestFlight builds expire after 90 days.
4. Testers install the TestFlight app on the iPhone and accept the invite.

### 8. App Review information (App Store Connect -> the app -> version page)

- Sign-in required: **yes**. User name / password: the reviewer guest account (we send it).
- Contact: Karim Antar, phone, admin@smartsetter.io.
- Notes (paste):

> SmartSetter Chat is the internal team chat of SmartSetter Inc (Canada), used by our staff and by
> invited client guests. It connects only to our own server, chat.smartsetter.io; there is no public
> sign-up. Please sign in with the demo account above (username and password fields; "Continue with
> Google" is for staff with a smartsetter.io Google Workspace account). The demo account is a guest
> account limited to a demo team with a welcome channel, where you can post messages, upload a
> photo, react and reply in threads. Push notifications are sent from our own server. The app is a
> rebranded build of the open-source Mattermost mobile app (Apache 2.0).

### 9. Privacy "nutrition labels" (App Privacy)

Privacy policy URL: **https://chat.smartsetter.io/privacy**. Answer "Yes, we collect data". None of
it is used for tracking, none is sold, all of it is **linked to the user**, purpose **App
Functionality** only:

| Apple category | What |
| --- | --- |
| Contact Info: Name, Email Address | account profile |
| User Content: Emails or Text Messages (chat messages), Photos or Videos, Audio Data (voice messages, call recordings when someone records a call), Other User Content (files) | the chat itself |
| Identifiers: User ID, Device ID | account id, push notification token |
| Diagnostics | **not collected** (crash reporting to third parties is off in this build) |
| Usage Data, Location, Contacts, Health, Financial, Browsing | not collected (the Wi-Fi name permission exists in the Mattermost code but our server doesn't ask for it) |

"Tracking": **No**. Data is processed by service providers on our behalf (AWS hosting; OpenAI only
when someone uses the AI assistant, call summaries or transcripts), which Apple doesn't count as
third-party sharing.

### 10. Export compliance

The app only uses standard encryption (HTTPS/TLS from iOS). `ITSAppUsesNonExemptEncryption` is
already `false` in Info.plist, so TestFlight and App Store builds normally skip the question. If it is
asked: "Does your app use encryption?" Yes -> "exempt: only standard encryption / uses encryption
limited to that within the Apple operating system" -> no documents needed. No French encryption
declaration is needed for this.

### 11. Age rating, category, pricing

Category: Business (secondary: Productivity). Price: Free. Age rating questionnaire: messaging with
other users (user-generated content), no gambling, no unrestricted web browsing.

### 12. Submit (only when Karim says so)

Version page -> pick the build -> screenshots and text (below) -> Add for Review -> Submit.

### App Store review risks and distribution choices

- **"Login-only internal app"**: Apple can reject an app that only staff of one company can use as
  not appropriate for the public App Store (guideline 4.2 minimum functionality, and the business
  apps rules in 3.2), and point to private distribution. The demo account and the notes above help.
- **Sign in with Apple (4.8)**: not required. The app has no public sign-up and staff use the company
  Google Workspace account (4.8 exempts business apps that sign in with an existing company account).
- **Account deletion (5.1.1(v))**: only required when an app lets people create accounts; ours
  doesn't (accounts are made by admins). The privacy page explains how to ask for deletion.
- **2.1 completeness**: the demo account must work during review; keep it active.
- **Background modes** (audio, VoIP, remote notifications) come from Mattermost's calls code; if
  Apple asks, they are used for calls and notifications.

Ways to ship on Apple, from most to least public:

| Option | Who can install | Cost | Notes |
| --- | --- | --- | --- |
| Public App Store listing | anyone (searchable) | in the $99 | Highest 4.2 risk |
| **Unlisted app** | anyone with the direct link, not searchable | in the $99 | Apply at developer.apple.com/support/unlisted/app-apply after the app exists; still App Review. Best fit if client guests must install it too. |
| **Custom app** (Apple Business Manager) | only organizations you name in ABM | in the $99 + free ABM | Enroll SmartSetter Inc in Apple Business Manager (business.apple.com, same D-U-N-S). In App Store Connect -> Pricing and Availability -> "Private distribution" to our ABM org; staff get it through ABM (managed devices or redemption codes). Hard for outside guests. |
| TestFlight only | up to 10,000 testers | in the $99 | Builds expire every 90 days; fine for a pilot, not long term |
| Enterprise Program | in-house only | $299 | Not for us (needs a large organization, strict review by Apple) |

Recommendation: submit as a normal app and, at submission, request **unlisted distribution**; if
Apple insists on private distribution, switch to a Custom app via Apple Business Manager.

---

## Google

### 1. Play Console, organization account ($25 USD one time)

1. play.google.com/console/signup with the company Google account (admin@smartsetter.io).
2. Account type **Organization**. Organization name **SmartSetter Inc**, D-U-N-S **204336119**
   (required for organization accounts), address 5 Eagle Lane, Cambridge, ON, website
   https://smartsetter.io, a contact email and phone that will be verified, and the public developer
   email shown on the listing (admin@smartsetter.io).
3. Pay $25. Google verifies the organization (can take a few days, may ask for documents). Also
   verify an Android phone in the Play Console app if asked.
4. Organization accounts do **not** need the "12 testers for 14 days" closed test that new personal
   accounts need before production.

### 2. Firebase (push for Android)

1. console.firebase.google.com -> Add project `SmartSetter Chat` (Google Analytics: off).
2. Add app -> Android -> package name **io.smartsetter.chat**, nickname SmartSetter Chat -> Register
   -> **Download google-services.json** -> GitHub secret `GOOGLE_SERVICES_JSON` (paste the file).
   The SHA-1 is not needed for push.
3. Project settings -> Cloud Messaging: "Firebase Cloud Messaging API (V1)" must be **Enabled**.
4. Project settings -> Service accounts -> **Generate new private key** -> a JSON file. That is the
   push proxy's key: give it to us for the chat server (`fcm-service-account.json`), not GitHub.
5. Run the workflow again so the Android build contains the real Firebase file.

### 3. Create the app and upload the first build by hand

1. Play Console -> Create app: name **SmartSetter Chat**, default language English (United States),
   App, Free, accept the declarations.
2. Download the AAB from the latest successful run (artifact `android`, file `SmartSetterChat-*.aab`).
3. Testing -> **Internal testing** -> Create new release -> Play App Signing: **Use Google-generated
   key** (Google keeps the app signing key; our upload key signs what we upload) -> upload the AAB ->
   release name as offered -> Save -> Review -> Start rollout to internal testing.
4. Testers tab: create an email list (up to 100 people), copy the opt-in link and send it to them.
   Internal testing releases are available within minutes, no review.

The Play API can't create the very first release of a new app, so this one is by hand; later uploads
come from CI.

### 4. Upload key

Already made and in the GitHub secrets (alias `smartsetter-upload`, SHA-256 above). If Play ever asks
for the upload certificate, we export it as `upload_certificate.pem`. If the key is lost, Google can
reset the upload key (Play Console -> Setup -> App signing -> Request upload key reset).

### 5. Service account for CI uploads

1. Google Cloud console (any project in the smartsetter.io org, e.g. the Firebase one) -> IAM and Admin
   -> Service accounts -> Create `play-upload` -> no roles -> Done -> Keys -> Add key -> JSON.
2. Play Console -> Users and permissions -> Invite new users -> the service account email -> App
   permissions: SmartSetter Chat -> **Release manager** (or "Release to testing tracks") -> Invite.
3. GitHub secret `PLAY_SERVICE_ACCOUNT_JSON` (paste the JSON).
4. Run the workflow with **Upload the AAB to the Google Play internal testing track** ticked. It
   uploads a **draft** release to Internal testing; you press "Start rollout" in Play Console.

### 6. App content forms (Play Console -> Policy -> App content)

- **Privacy policy**: https://chat.smartsetter.io/privacy
- **App access**: "All or some functionality is restricted" -> add the reviewer guest account
  (username, password) with the same notes as for Apple.
- **Ads**: no ads.
- **Content rating** (IARC questionnaire): category "Communication" / social; users can interact and
  exchange messages, photos and files; no violence, sexual content, gambling or drugs. Expect a low
  rating with "Users Interact".
- **Target audience**: 18 and over.
- **Data safety**:
  - Collects data: yes. Shares data with third parties: no (hosting and AI providers act on our behalf).
  - Encrypted in transit: yes. Users can ask for deletion: yes (admin@smartsetter.io, see privacy page).
  - Types: Personal info (name, email address, user IDs); Messages (other in-app messages); Photos and
    videos; Audio (voice or sound recordings, call recordings); Files and docs; Device or other IDs
    (push token). All: collected, not shared, required, purpose **App functionality** (and Account
    management for name/email). App activity, location, contacts, financial, health: not collected.
- **Government app / financial / health features**: no.
- **News app**: no.

### 7. Store listing and release

Main store listing (text and graphics below) -> then Testing -> Closed or Production when Karim decides.

### Private distribution on Android

| Option | Who can install | Notes |
| --- | --- | --- |
| Public Play listing | anyone | Fine for Google (no "internal app" rule like Apple's); low visibility in search anyway |
| Internal / closed testing only | up to 100 (internal) or listed testers (closed) | Good for a pilot; testers opt in with a link |
| **Managed Google Play private app** | only our Google Workspace organization | Play Console -> the app -> Setup -> Advanced settings -> Managed Google Play -> add our organization ID (Google Admin -> Account -> Account settings, "Customer ID"). Staff install it from the Play Store in their work profile / managed device. Outside guests can't get it. Can't be made public later. |
| Signed APK from our site | anyone with the file | Possible (CI builds one), but no automatic updates; not recommended |

Recommendation: public listing (or closed testing first), since client guests use Chat too. Use
Managed Google Play only if the app should be staff-only.

---

## Store text (paste-ready)

- **App name**: SmartSetter Chat
- **Subtitle** (Apple, 30 chars): `Team chat for SmartSetter`
- **Short description** (Google, 80 chars): `Channels, direct messages, calls and alerts for the SmartSetter team.`
- **Promotional text** (Apple, 170 chars): `Chat with the SmartSetter team and our clients: channels, direct messages, threads, calls and ERP alerts, with notifications on your phone.`
- **Keywords** (Apple, 100 chars): `team chat,messages,channels,calls,smartsetter,work chat,notifications,collaboration`
- **Description**:

> SmartSetter Chat is the team chat for SmartSetter Inc, our staff and our invited clients.
>
> - Channels for teams and projects, direct and group messages, and threads
> - Notifications on your phone for direct messages, mentions and replies
> - Voice and video calls with screen sharing
> - Share photos, files and voice messages
> - Search messages and files
> - Urgent and important messages with acknowledgements
> - ERP alerts and bookings from SmartSetter's own systems
>
> The app connects to SmartSetter's own server (chat.smartsetter.io) by itself. Sign in with your
> smartsetter.io Google account, or with the email and password from your invitation. There is no
> public sign-up: accounts are created by SmartSetter admins.
>
> Based on the open-source Mattermost mobile app.

- **Support URL**: https://chat.smartsetter.io (the page lists admin@smartsetter.io; /support and /help are NOT
  pages, they fall into the web app)
- **Marketing URL**: https://chat.smartsetter.io
- **Privacy policy URL**: https://chat.smartsetter.io/privacy
- **Copyright**: 2026 SmartSetter Inc

## Screenshots and graphics

Screenshots come only from a temporary demo team with made-up people and data (never real staff
chats or clients). We take them on CI simulators/emulators at these sizes:

| Store | Size (portrait, px) | How many |
| --- | --- | --- |
| Apple iPhone 6.9" (required) | 1320 x 2868 (or 1290 x 2796) | 3 to 10 |
| Apple iPhone 6.5" (only if 6.9" is missing) | 1284 x 2778 (or 1242 x 2688) | 3 to 10 |
| Apple iPad 13" (required: the app runs on iPad) | 2064 x 2752 (or 2048 x 2732) | 3 to 10 |
| Google Play phone | 1080 x 1920 to 1440 x 3200 (9:16 to 9:20, each side 320 to 3840) | 2 to 8 (4+ recommended) |
| Google Play 7" and 10" tablet | optional | |
| Google Play app icon | 512 x 512 PNG | 1 (from smartsetter/logo512.png) |
| Google Play feature graphic | 1024 x 500 PNG/JPG | 1 (made from the landing page og-image style) |

Suggested set: login screen, channel list, a channel with messages and reactions, a thread, a call,
notification settings.
