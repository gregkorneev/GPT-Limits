# Build and validation

[Agent index](index.md)

Use macOS 26+ and Xcode 26+. The generated Xcode project is tracked. Edit project.yml then run xcodegen generate when targets, source membership or build settings change.

- `scripts/test.sh` runs offline fixtures and validates wiki references.
- `scripts/build.sh CODE_SIGNING_ALLOWED=NO` compiles the host and extension without installing.
- `scripts/local.sh` applies ad hoc signatures to both products and opens the debug app. Quit the previous instance before rebuilding.
- For a macOS team-prefixed App Group, sign in to Xcode and create an Apple Development identity. Quit the previous app. Run `DEVELOPMENT_TEAM=YOURTEAMID scripts/development.sh` with the local 10-character team ID. Xcode signs both targets in .build/development. The script checks both signatures and group identifiers before launching. Keep personal identifiers out of project.yml. Personal Team access still requires a live test. Confirm a refresh writes fresh snapshots and a widget displays them. See [Apple’s container guidance](https://developer.apple.com/documentation/xcode/accessing-app-group-containers).
- `scripts/local.sh` substitutes the original group prefix for ad hoc builds. It cannot validate Apple Development signing.

Check registration with `pluginkit -m -i com.gregkorneev.GPTLimits.Widgets`. Check Console under subsystem com.gregkorneev.GPTLimits for cache errors. Registration alone does not establish shared access. With ad hoc signing macOS can deny writes or reads. Verify actual widget data with development signing before distribution.

Local verification on macOS with ad hoc signatures returned Cocoa error 513 for both cache writes. The menu bar continues to show live in-memory results.

## App icon

GPTLimits uses `App/AppIcon.icon` (Quota Orbit). XcodeGen includes the package as a single wrapper.icon resource via App. Keep ASSETCATALOG_COMPILER_APPICON_NAME set to AppIcon in project.yml. Do not add a second AppIcon in Assets.xcassets.

Edit the 1024 × 1024 masters in `design/app-icon/`. Open the document in Xcode’s Icon Composer. Replace 01-quota-arc.svg in the back group “01 — Quota Arc” and 02-quota-marker.svg in the front group “02 — Quota Marker”. Keep the full canvas and original positions. Check the grid before saving. Both groups use automatic highlights, 30% translucency and neutral shadows. Leave blur and refraction off. The background runs vertically from #2379D8 to #163B91, or #184B8B to #101D3B in Dark. Dark uses #D4E9FF and #68DDB1 for the two shapes. Clear and Tinted use automatic mono rendering.

Verified on macOS 27.3 with Xcode and Icon Composer 27.3. Run the three commands above for generation, tests and build. The following exports a preview using the editor’s bundled tool. Repeat for Default, Dark, ClearLight, ClearDark, TintedLight and TintedDark with generations 26 and 27. A generation preview does not test macOS 26 itself.

```sh
"$(xcode-select -p)/../Applications/Icon Composer.app/Contents/Executables/ictool" \
  App/AppIcon.icon --export-image --output-file .build/orbit.png \
  --platform macOS --rendition Default --width 256 --height 256 --scale 1 --design-generation 27
```

Check CFBundleIconName and CFBundleIconFile in the built Info.plist, Assets.car and AppIcon.icns in Contents/Resources. For a temporary Dock check launch the stopped debug app with `open .build/Build/Products/Debug/GPTLimits.app --args -showDock YES`, then quit and reopen normally.
