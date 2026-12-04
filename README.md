# FFM Field Force — iOS starting skeleton (Swift)

This is a **starting point** that mirrors the current Android app's core flow only:

- **Start** button → begins high-accuracy background tracking, tags the next point with `startStopFlag = 1`.
- **Stop** button → records a stop point (`startStopFlag = 2`) and halts updates.
- **Sync** button → uploads stored points to `POST https://ffm.afplgis.com/location`.
- **Tracking logic = identical** to `LocationService.java`:
  - Accuracy filter: reject fixes worse than `10 m`
  - Speed gate: reject jumps > `35 m/s`
  - EMA smoothing: `alpha = 0.35`
  - Distance gate: only save after moving `≥ 2 m`
  - Start/stop flags (`1` / `2`) attached to the next saved point
- **16-minute auto-sync** timer (matches the intended "16 minutes" cadence).

> NOTE: The Android code literally schedules `16, TimeUnit.SECONDS` but the comment/log says
> "16 minutes". WorkManager rounds that up to ~15 min anyway. Here we use a real **16 × 60 s** timer.

## How to use (Xcode)

1. Create a new iOS App project in Xcode (SwiftUI, Swift, iOS 16+). Name it `FFMFieldForce`.
2. Delete the auto‑generated `ContentView.swift` / `FFMFieldForceApp.swift` and add the `.swift`
   files from this folder (drag them in, "Copy items if needed").
3. Add these keys to **Info.plist** (required or iOS will silently drop location):
   - `NSLocationWhenInUseUsageDescription` = "Track field force visits while using the app."
   - `NSLocationAlwaysAndWhenInUseUsageDescription` = "Track field force visits in the background."
   - `NSLocationAlwaysUsageDescription` = "Track field force visits in the background." (older iOS)
   - **Background Modes → Location updates** = ON
     (or `UIBackgroundModes` array containing `location`).
4. Run on a **real device** (Simulator has no real GPS). Pick "Always" when asked for permission.
5. Tap **Start**, move around, tap **Stop**, then **Sync**. Auto-sync also fires every 16 min.

## Files

| File | Purpose |
|---|---|
| `FFMFieldForceApp.swift` | App entry — shows Login or Tracking based on session |
| `Auth/AuthSession.swift` | 30-day session store (USER_ID + UD), stable DEVICE_ID |
| `Auth/LoginService.swift` | `GET /usercheck` credential check (same params as Android) |
| `Views/LoginView.swift` | The login screen (User ID + Password) |
| `Models/TrackPoint.swift` | The saved point model (+ server payload) |
| `Tracking/LocationTracker.swift` | CLLocationManager + same smoothing/gating logic |
| `Storage/TrackStore.swift` | Local persistence (JSON) + batch fetch/delete |
| `Sync/SyncManager.swift` | Manual + 16-minute auto-sync to `POST /location` |
| `Views/TrackingView.swift` | The Start / Stop / Sync screen |

## Login parity with Android `LoginActivity`

- Same endpoint: `GET https://ffm.afplgis.com/usercheck`
- Same query params: `user_id`, `password`, `v=7.0`, `active=yes`,
  `device_model`, `android_version`, `device_id` ( + `platform=ios` added).
- Same success shape: `{ "status": "success", "ud": "..." }`.
- Same **30-day** session; auto-login if still valid; user id passed into tracking.

## What is NOT here yet (by design — "just the start")

- The Re-Structure video + 2 document uploads (S3 presign). Can be added later; the same
  presign backend is reused.
- Map display (MapKit `MKPolyline`).
- Full `LocationEntity` schema (`input1..21`, selfie base64, etc.) — `TrackPoint.serverJSON()`
  sends the core fields; extend it to match your server if it needs the full schema.

## Key iOS difference vs Android

Android uses a **foreground service** for uninterrupted background tracking. iOS has no such
thing — it uses `allowsBackgroundLocationUpdates` + the **blue status-bar indicator**, and iOS
throttles aggressive polling. For true long-running sync while backgrounded, add
`BGTaskScheduler` later. For a starting point, the in-app `Timer` + location updates cover it.

---

## Install on a real iPhone WITHOUT a Mac (build in the cloud + Sideloadly)

You don't need a Mac. Build the app on **GitHub's free macOS runners**, then sign + install from
**Windows** with **Sideloadly**. One-time setup ~15–20 min.

### A. Put this folder in its own GitHub repo
1. Create a new **empty** repo on github.com (e.g. `ffm-ios`). Do **not** init with a README.
2. In a terminal, from **inside the `ios_swift` folder**:
   ```bash
   git init
   git add .
   git commit -m "iOS start"
   git branch -M main
   git remote add origin https://github.com/<you>/ffm-ios.git
   git push -u origin main
   ```
   The `.github/workflows/ios-build.yml` and `project.yml` here must be at the repo root
   (they already are relative to this folder).

### B. Let GitHub Actions build the .ipa
1. Repo → **Actions** tab → **"Build iOS unsigned IPA"** → **Run workflow**.
2. Wait ~5–10 min. Open the run → download the **`FFMFieldForce-ipa`** artifact (a zip → unzip
   to get `FFMFieldForce.ipa`).

### C. Sign + install on the iPhone from Windows (Sideloadly)
1. Install **iTunes** (from apple.com, NOT the Microsoft Store version) and **Sideloadly**
   (sideloadly.io).
2. Connect the iPhone by USB → tap **Trust** on the phone.
3. Open **Sideloadly** → drag in `FFMFieldForce.ipa` → enter the **friend's Apple ID** (they will
   get a 2FA prompt; enter the code).
4. Click **Start**. Sideloadly signs the app and installs it.
5. On the iPhone: **Settings ▸ General ▸ VPN & Device Management ▸ [Apple ID] ▸ Trust**.
6. Open **FFM Field Force** → allow **Location → Always**.

### D. The free-account reality (important)
- A **free Apple ID** build **expires in 7 days** → re-run Sideloadly step C to refresh.
- For 4–5 staff phones this must be repeated **weekly per device**.
- The **$99/yr Apple Developer Program** → **TestFlight** removes all of this (90-day builds,
  auto-updates, no cable). Strongly recommended once this is real.

> If the GitHub build fails, open the failed step's log — usually a Swift compile error; paste it
> here and it can be fixed.

