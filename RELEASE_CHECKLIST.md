# AETHER DRIVE — Google Play Release Checklist

## 1. Keystore Creation (Run Once on Local Machine — Never Commit!)
```bash
keytool -genkeypair -v -keystore aether-release.jks -alias aether_key \
  -keyalg RSA -keysize 2048 -validity 10000
```

## 2. Export Signed AAB
- Set `gradle_build/export_format=1` (AAB) and `gradle_build/use_gradle_build=true` only when building a signed Play Store bundle with Android Studio / SDK installed.
- Sign using `aether-release.jks` via Godot Export UI or environment variables (`GODOT_ANDROID_KEYSTORE_RELEASE_PATH`, `GODOT_ANDROID_KEYSTORE_RELEASE_USER`, `GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD`).

## 3. Data Safety & Permissions Audit
- Permissions requested: `VIBRATE` only.
- Network / trackers / ads: None (`internet=false`).
- Saves: App-scoped local `user://` storage with SHA-256 integrity validation.

## 4. On-Device QA Gate
- Install debug APK on target mid-range Android (e.g., 6–8 GB RAM, Vulkan 1.1+).
- Run 30-minute thermal soak test across Metropolis → Mountain → Coastline → Desert → Countryside.
- Verify safe-area notch insets, Arabic RTL text alignment, pause/resume save persistence, and fuel/garage zones.
