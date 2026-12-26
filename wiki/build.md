# Build and validation

[Agent index](index.md)

Use macOS 26+ and Xcode 26+. The generated Xcode project is tracked. Edit project.yml then run xcodegen generate when targets, source membership or build settings change.

- `scripts/test.sh` compiles Swift 6 offline fixtures covering discovery, approval, RPC framing and Monitor request lifecycle and validates wiki references.
- `scripts/build.sh CODE_SIGNING_ALLOWED=NO` compiles the menu bar app without installing.
- `scripts/local.sh` applies an ad hoc signature and opens the debug app. Quit the previous instance before rebuilding.

## App icon

GPTLimits uses `App/AppIcon.icon` (Quota Orbit). XcodeGen includes the package as a single wrapper.icon resource via App. Keep ASSETCATALOG_COMPILER_APPICON_NAME set to AppIcon in project.yml. Do not add a second AppIcon in Assets.xcassets.

Edit the 1024 × 1024 masters in `design/app-icon/`. Open the document in Xcode’s Icon Composer. Replace 01-quota-arc.svg in the back group “01 — Quota Arc” and 02-quota-marker.svg in the front group “02 — Quota Marker”. Keep the full canvas and original positions. Check the grid before saving. Both groups use automatic highlights, 30% translucency and neutral shadows. Leave blur and refraction off. The document uses an automatic gradient based on #0088FF and inherits the SVG fills. Icon Composer derives the other appearances automatically.

Verified on macOS 27.3 with Xcode and Icon Composer 27.3. Run the three commands above for generation, tests and build. The following exports a preview using the editor’s bundled tool. Repeat for Default, Dark, ClearLight, ClearDark, TintedLight and TintedDark with generations 26 and 27. A generation preview does not test macOS 26 itself.

```sh
"$(xcode-select -p)/../Applications/Icon Composer.app/Contents/Executables/ictool" \
  App/AppIcon.icon --export-image --output-file .build/orbit.png \
  --platform macOS --rendition Default --width 256 --height 256 --scale 1 --design-generation 27
```

Check CFBundleIconName and CFBundleIconFile in the built Info.plist, Assets.car and AppIcon.icns in Contents/Resources. For a temporary Dock check launch the stopped debug app with `open ".build/Build/Products/Debug/GPT Limits.app" --args -showDock YES`, then quit and reopen normally.
