# SPEED STORM — Android Release Checklist

This checklist is for a future production release. The GitHub Actions workflow currently produces a debug APK only.

## 1. Production signing

- [ ] Generate a release keystore outside the repository.
- [ ] Store the keystore and passwords in protected GitHub Actions secrets or a secure local secret store.
- [ ] Configure Godot's release signing settings without committing private credentials.
- [ ] Export and inspect a signed Android App Bundle (AAB).
- [ ] Verify the package ID remains `com.aetherdrive.game` when upgrading an existing installation.

Example one-time keystore command (run securely and back up the keystore):

```bash
keytool -genkeypair -v -keystore speed-storm-release.jks -alias speed_storm \
  -keyalg RSA -keysize 2048 -validity 10000
```

## 2. Device QA

- [ ] Install the exported APK/AAB on the minimum supported Android version and a representative mid-range device.
- [ ] Verify touch steering, throttle, brake, handbrake, camera and headlights.
- [ ] Verify switching all four garage vehicles updates the model and vehicle-specific physics.
- [ ] Verify chunk streaming and landmark spawn/despawn while driving between regions.
- [ ] Verify English and Arabic translations, RTL layout, safe-area insets and screen orientation.
- [ ] Verify pause/resume, save persistence and recovery.
- [ ] Run a 30-minute thermal and memory soak test across all five regions.

## 3. Permissions and data safety

- [ ] Inspect the final APK/AAB manifest rather than relying only on export-preset settings.
- [ ] Confirm that requested permissions match shipped features.
- [ ] Review save-data storage, crash reporting and any future network services.
- [ ] Update store privacy disclosures if data collection or network features are introduced.

## 4. Store readiness

- [ ] Produce final icon, screenshots, feature graphic and localized store descriptions.
- [ ] Verify target SDK and Google Play policy requirements at release time.
- [ ] Complete crash-free startup and gameplay verification.
- [ ] Keep debug APKs and release AABs clearly separated.
