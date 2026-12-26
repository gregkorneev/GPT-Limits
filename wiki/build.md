# Build and validation

[Agent index](index.md)

Use macOS 26+ and Xcode 26+. The generated Xcode project is tracked. Edit project.yml then run xcodegen generate when targets, source membership or build settings change.

- `scripts/test.sh` runs offline fixtures and validates wiki references.
- `scripts/build.sh CODE_SIGNING_ALLOWED=NO` compiles the host and extension without installing.
- `scripts/local.sh` applies ad hoc signatures to both products and opens the debug app. Quit the previous instance before rebuilding.
- For development signing select the same Team for both targets in Xcode, enable App Groups with group.com.gregkorneev.GPTLimits and run GPTLimits. If changing the group, update both entitlements and Cache.group together.

Check registration with `pluginkit -m -i com.gregkorneev.GPTLimits.Widgets`. Check Console under subsystem com.gregkorneev.GPTLimits for cache errors. Registration alone does not establish shared access. With ad hoc signing macOS can deny writes or reads. Verify actual widget data with development signing before distribution.

Local verification on macOS with ad hoc signatures returned Cocoa error 513 for both cache writes. The menu bar continues to show live in-memory results.

## App icon

The host target selects AppIcon via ASSETCATALOG_COMPILER_APPICON_NAME in project.yml. App/Assets.xcassets/AppIcon.appiconset contains transparent PNGs at 16, 32, 128, 256 and 512 points in both scales. Use icon_512_2x.png as the 1024 px master. Xcode generates AppIcon.icns and both CFBundleIcon keys. Status bar glyphs are independent.
