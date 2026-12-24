# SPEED STORM — Android Release Checklist

This checklist is for a future production release. The GitHub Actions workflow currently produces a debug APK only.

## 1. Production signing

- [ ] Generate a release keystore outside the repository.
- [ ] Store the keystore and passwords in protected GitHub Actions secrets or a secure local secret store.
- [ ] Configure Godot release signing without committing private credentials.
- [ ] Export and inspect a signed Android App Bundle (AAB).
- [ ] Verify the package ID remains com.aetherdrive.game when upgrading an existing installation.

Example one-time keystore command (run securely and back up the keystore):

~~~bash
keytool -genkeypair -v -keystore speed-storm-release.jks -alias speed_storm \
  -keyalg RSA -keysize 2048 -validity 10000
~~~

## 2. World and device QA

- [ ] Import all V12 assets in Godot 4.3 without resource or shader errors.
- [ ] Install the exported ARM64 APK on a representative Android device.
- [ ] Verify touch steering, throttle, brake, handbrake, camera and headlights.
- [ ] Verify all four garage vehicles and vehicle-specific physics.
- [ ] Drive the urban/coastal/countryside loop in both directions.
- [ ] Drive the mountain branch and verify road/terrain collision at every chunk boundary.
- [ ] Verify lake shoreline, fountain, waterfall and generated terrain on device.
- [ ] Verify the approved Bridge V5 lower-roadway collision and both ground-level approach ramps after import; do not alter its model, placement or collision baseline during unrelated integration work.
- [ ] Verify English and Arabic translations, RTL layout, safe-area insets and screen orientation.
- [ ] Verify pause/resume, save persistence and recovery.
- [ ] Run a 30-minute thermal and memory soak test across all three zones.

## 3. Permissions and data safety

- [ ] Inspect the final APK/AAB manifest rather than relying only on export-preset settings.
- [ ] Confirm requested permissions match shipped features.
- [ ] Review save-data storage, crash reporting and future network services.
- [ ] Update store privacy disclosures if data collection or network services are introduced.

## 4. Store readiness

- [ ] Produce final icon, screenshots, feature graphic and localized store descriptions.
- [ ] Verify target SDK and Google Play policy requirements at release time.
- [ ] Complete crash-free startup and gameplay verification.
- [ ] Keep debug APKs and release AABs clearly separated.
