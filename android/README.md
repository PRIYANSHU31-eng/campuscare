# CampusCare for Android

A native Kotlin / Jetpack Compose client for the CampusCare maintenance portal used in the BMSIT pilot. Version 0.2 follows the website's Hallmark Console design: graphite dark surfaces, 1 dp hairlines and no shadows. Amber marks the one primary action on a screen, the current step and people. Cool blue marks measured readings such as complaint numbers, times, counts and scores. Green and red are kept for status. The app is dark on every phone, whatever the system theme.

The screenshots in `docs/` show the 0.1 preview's earlier light design and are kept only as history.

## Install the current BMSIT build

Download the `CampusCare-Android-BMSIT` artifact from the [latest successful Android build](https://github.com/rohitk987/campuscare/actions/workflows/android-build.yml), unzip it and install `CampusCare-Android-BMSIT.apk` on Android 8.0 or later. Open **CampusCare**, then **Sign in and verify BMSIT email**. The app connects to the [CampusCare portal](https://campuscare-dln.pages.dev). Students need an official BMSIT account, a current approved enrolment record and email code verification.

This APK is a debug-signed development preview, not a Play Store release. Android may ask you to allow installation from the app used to open the APK. Each GitHub build is signed with a new debug key, so Android will not install one build over another: uninstall the earlier CampusCare app first, then sign in again.

## Implemented screens and workflows

- Home: quick actions, complaint counts and recent complaints. Verifiers and administrators see the most urgent open complaints first.
- Helpdesk: search, category and status filters, own complaints, followed issues, review queue and assigned work. Each complaint shows its priority score and band (Critical, High, Medium or Low) from the server's triage.
- To do (verifiers and administrators): the website's To do view from Insights. Jobs to assign with a suggested technician (administrators can assign one job or all of them), possible duplicates with plain reasons and a two-step merge, photos sent with two different reports, repeated problems in one place, the five complaints to fix first with the main reason for each, reporters to watch, and this week's reported and fixed counts. It reads `GET /api/campuscare?op=insights`; nothing changes until someone confirms.
- New report: precise-location permission, a fresh GPS or network reading, the server's boundary check, building suggestions, floor and area selectors, item details and duplicate suggestions.
- Evidence: native camera capture, rotation and resizing, EXIF GPS metadata, a fresh location with the upload, authenticated multipart upload and an evidence-expiry countdown. There is no gallery picker. Each photo carries its fingerprint (a 64-bit dHash) in the same `photoHash` form field the website sends, so a photo reused across reports is caught whether it came from the app or a browser.
- Complaint detail: private photo download, location evidence, history, staff verification, assignment, repair progress, hold and resume, resolution confirmation, comments and reviewed reopening. Reviewers also see the triage: the main reason for the priority, the reporter's record, the suggested technician (preselected when assigning), likely duplicates and the photo fingerprint with any reuse.
- Updates: notifications with direct complaint links and mark all read.
- Administration: add and edit sites and buildings, add areas, approve and deactivate members, assign site scopes and update workspace settings. Workspaces are not created from the app; the pilot has a single BMSIT workspace.
- Emergency instructions remain available without location or camera permission.
- Profile, sign-out, a configurable trusted server origin and state that survives activity recreation.

New reports require location and photo evidence. Sign-in, tracking, comments and reopening requests do not require the reporter to be on site. The server remains authoritative for memberships, scopes, evidence freshness, duplicate submissions, workflow permissions and every triage score.

### How the photo fingerprint matches the website

The website hashes the encoded JPEG after the browser decodes it and draws it at 9 × 8 pixels on a canvas. Chrome draws that canvas with plain bilinear sampling and no mipmaps. The app hashes the same uploaded bytes and scales them with `Bitmap.createScaledBitmap(..., filter = true)`, which uses the same Skia bilinear sampling. In a headless Chrome 153 comparison on four camera-sized test photos, bilinear sampling agreed with the browser within 1 bit of 64, while area averaging differed by 11 to 28 bits. The grey weights, bit order and hex format are ported from `lib/algorithms.ts` and pinned by `PhotoFingerprintTest`.

## Authentication and current limits

The sign-in WebView opens CampusCare's direct BMSIT email and code login. No ChatGPT account is required. Tap **Check sign-in** after verifying the code. Native requests use the shared same-origin session cookies. HTTP 401 and 428 responses and explicitly classified enrolment, domain or deactivation denials clear protected state; ordinary workflow permission errors keep the session. Old request responses are discarded after access changes. Sign-out revokes the CampusCare session and clears local state. No identity headers, passwords, bypass tokens or service credentials are embedded in the app. Cookies are never sent to another origin during redirects, and production connections require HTTPS.

**The direct email code flow has not yet been verified on a physical phone.** The WebView shows CampusCare's own email and code form and shares its session with native requests. If institutional SSO is added later, validate that provider's supported native sign-in flow separately.

Protected data requires the server-checked BMSIT identity, a code-verified session, a current enrolment or explicitly approved staff role, and active membership. Institutional SSO, background push notifications and Play Store publication are outside this preview. Existing server limitations described in the root README still apply.

GPS accuracy varies indoors and does not identify a floor. The app rejects location readings flagged as mock, but neither GPS nor a camera intent proves physical presence or a genuine defect. Staff verification is still required.

## Open and build

Open this `android/` directory in Android Studio, or use JDK 17 and Android SDK 35 from the command line. The checked-in Gradle wrapper pins Gradle 8.11.1 with its distribution checksum.

```sh
./gradlew :app:assembleDebug
```

On Windows:

```powershell
.\gradlew.bat :app:assembleDebug
```

The output is `app/build/outputs/apk/debug/app-debug.apk`. GitHub Actions builds an APK, publishes it for 90 days and then runs the unit tests on every push to `main` or to a branch named `android-*` that changes Android source or Gradle configuration. You can also start the **Android APK** workflow by hand from the Actions tab. Set `ANDROID_HOME` to your installed SDK, or use an untracked `local.properties` containing `sdk.dir=...`. Signing keys and machine-specific paths are excluded from source control.

On a machine with limited space, `CAMPUSCARE_BUILD_ROOT` can place module build output on another drive; `GRADLE_USER_HOME` and Gradle's `--project-cache-dir` control the other caches.

## Run against the local backend

Follow the root README to migrate and start the web backend at `http://127.0.0.1:5173`. Then:

```sh
adb reverse tcp:5173 tcp:5173
```

In the app, open **Connection settings** and use `http://127.0.0.1:5173`. Debug builds also accept the emulator host alias `10.0.2.2`. HTTP for any other host is rejected, and production builds accept HTTPS only.

## Android verification

Unit tests (no device, server or mail provider needed): `AccessPolicyTest` covers access-loss classification and `PhotoFingerprintTest` pins the fingerprint to vectors produced by the website's own `lib/algorithms.ts`.

```sh
./gradlew :app:testDebugUnitTest
```

Device tests for the BMSIT access handling start an in-process loopback HTTP fixture and check code expiry, enrolment revocation, ordinary permission errors, identity changes, stale responses and cookies, redirect cancellation, shared cookies and the logout endpoint:

```sh
./gradlew :app:connectedDebugAndroidTest -Pandroid.testInstrumentationRunnerArguments.class=com.campuscare.app.NativeAccessTest
```

The other instrumentation tests (`MobileUiTest`, `NativeReportFlowTest`, `ApiIntegrationTest`) are historical. They were written for the earlier multi-workspace preview, look for its old sign-in label and workspace switcher, and need their tagged local backend; they must be updated before they can run against the current app. `scripts/test-local.ps1` remains for that backend.

Physical camera behaviour, real campus boundaries and accuracy, the To do actions against live data and production sign-in still need a pilot on actual phones. See `TESTING.md` for recorded results and their scope.

## Source layout

| File | Purpose |
| --- | --- |
| `MainActivity.kt` | App shell, bottom navigation, home, helpdesk, updates and profile |
| `Design.kt` | Hallmark Console colours, theme and shared components |
| `AppState.kt` | Workspace and triage state, available workflow actions |
| `AuthScreen.kt`, `ApiClient.kt` | Portal sign-in, safe connection settings, authenticated requests |
| `ReportScreen.kt`, `DeviceEvidence.kt` | Reporting wizard, permissions, camera, geotagging and the photo fingerprint |
| `Fingerprint.kt` | dHash and Hamming distance, ported from the website |
| `TicketScreen.kt` | Evidence, triage, timeline and repair or review actions |
| `TodoScreen.kt`, `TodoModel.kt` | Staff To do list built from the server's insights |
| `Plain.kt` | Plain-language triage reasons, ported from the website's `app/plain.ts` |
| `ManagementScreen.kt` | Sites, buildings, areas, members and settings |
| `src/test/`, `src/androidTest/` | Unit tests and device tests |

## References

- The website's design tokens: `app/tokens.css`
- [Android WebView and authentication guidance](https://developer.android.com/develop/ui/views/layout/webapps)
- [Android command-line builds](https://developer.android.com/build/building-cmdline)
