# Hello Wearables World

An iOS app that streams live video from **Meta Ray-Ban smart glasses** to your iPhone in real time.

## What It Does

- Registers your iPhone with the Meta AI / Wearables SDK
- Connects to your Meta Ray-Ban glasses over the Meta Wearables DAT (Data Access Toolkit)
- Streams live video from the glasses' camera to your phone at up to 30fps
- Lets you capture photos from the glasses mid-stream
- Handles device connection/disconnection automatically

## Requirements

- iOS device (iPhone)
- Meta Ray-Ban smart glasses
- Meta AI app installed and logged in
- Xcode 15+
- [meta-wearables-dat-ios](https://github.com/facebookincubator/meta-wearables-dat-ios) SDK `0.7.0`

## Project Structure

```
Hello Wearables World/
├── Hello_Wearables_WorldApp.swift   # App entry point, configures Wearables SDK
├── ContentView.swift                # Onboarding: registration + camera permission steps
├── DeviceSessionManager.swift       # Manages glasses device session lifecycle
└── StreamView.swift                 # Live video stream UI + photo capture
```

## How It Works

### 1. Onboarding (`ContentView`)
The app walks the user through two steps before streaming:
1. **Connect with Meta AI** — registers the app with the Wearables SDK via OAuth
2. **Grant Camera Access** — requests iOS camera permission required by the SDK

### 2. Device Session (`DeviceSessionManager`)
Monitors for glasses connection using an `AutoDeviceSelector`. When glasses are detected, it automatically creates and starts a `DeviceSession`. If the glasses disconnect, it cleans up the session and waits for reconnection.

### 3. Live Stream (`StreamView` + `StreamSessionViewModel`)
Once a session is active, a `Stream` is created with:
- **Codec**: Raw
- **Resolution**: High
- **Frame Rate**: 30fps

Video frames are received via a publisher and rendered as a `UIImage` in real time. A capture button lets the user take a JPEG photo from the glasses.

## Getting Started

1. Clone the repo
2. Open `Hello Wearables World.xcodeproj` in Xcode
3. **Configure your `Info.plist`** — add an `MWDAT` dictionary with these 4 keys:

| Key | Type | Value |
|---|---|---|
| `MetaAppID` | String | Your Meta App ID (from [Meta for Developers](https://developers.facebook.com/)) |
| `AppLinkURLScheme` | String | `hellowearablesworld:/` (or your custom URL scheme) |
| `TeamID` | String | Your Apple Developer Team ID (found in Xcode → Signing & Capabilities) |
| `ClientToken` | String | Your Meta App Client Token (from Meta for Developers → Settings → Advanced) |

   In raw `Info.plist` XML this looks like:
   ```xml
   <key>MWDAT</key>
   <dict>
       <key>MetaAppID</key>
       <string>YOUR_META_APP_ID</string>
       <key>AppLinkURLScheme</key>
       <string>hellowearablesworld:/</string>
       <key>TeamID</key>
       <string>YOUR_TEAM_ID</string>
       <key>ClientToken</key>
       <string>YOUR_CLIENT_TOKEN</string>
   </dict>
   ```

4. Connect your iPhone and select it as the run target
5. Build & run (`⌘R`)
6. On first launch, tap **Connect with Meta AI** and follow the login flow
7. Grant camera access when prompted
8. Put on your Meta Ray-Ban glasses — the stream will start automatically

## Dependencies

Managed via Swift Package Manager:

| Package | Version |
|---|---|
| `meta-wearables-dat-ios` | 0.7.0 |

## Tutorial

Watch the full setup and demo walkthrough on YouTube: [Video Tutorial](<link>)

## Notes

- The app uses `MWDATCore` for registration, permissions, and device sessions
- The app uses `MWDATCamera` for video streaming and photo capture
- The Wearables SDK is configured at app launch via `Wearables.configure()`
- Deep link handling (`onOpenURL`) is set up for the Meta AI OAuth registration callback
