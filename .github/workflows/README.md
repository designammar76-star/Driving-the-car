# AETHER DRIVE CI

- `android.yml` builds the ARM64 Debug APK from `aether_drive_v1_playable.zip`.
- `aether-inspect.yml` and `aether-inspect-details.yml` audit the archived Godot project and export configuration.
- The Godot project remains versioned in the archive; CI extracts it into a temporary build directory.
