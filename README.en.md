<p align="center"><a href="README.md">Русский</a> · <strong>English</strong></p>

<p align="center">
  <img src="docs/images/icon.png" width="112" alt="GPT Limits app icon">
</p>

<h1 align="center">GPT Limits</h1>

<p align="center">
  <strong>ChatGPT and Codex limits in your Mac menu bar</strong><br>
  See how much of your five-hour and weekly limits remains and when each resets.<br>
  Compare all your profiles in one window or keep just the percentages you need in the menu bar.
</p>

<p align="center">
  <a href="#installation">Installation</a> ·
  <a href="#profiles">Profiles</a> ·
  <a href="#faq">FAQ</a>
</p>

<p align="center">
  <img src="docs/images/dashboard.png" width="760" alt="GPT Limits showing remaining limits and reset times for work and personal profiles">
</p>

## In the menu bar

Click the percentage next to a profile icon to see its available time windows, reset times, and last update. GPT Limits checks **every three minutes**. Click the refresh arrow in any profile to update all profiles at once, including those hidden from the menu bar.

<p align="center">
  <img src="docs/images/panel.png" width="348" alt="Work profile with 84% of the five-hour limit and 62% of the weekly limit remaining">
</p>

In Settings, choose whether the menu bar shows your **five-hour** or **weekly** limit. If your preferred period is unavailable, the app shows the first available one. Click the eye icon in any profile to hide or show all profile names. Icons and percentages stay visible.

## Profiles

GPT Limits automatically looks for your default profile and profiles created with CodexProfileLauncher. Each profile has its own name, icon, and menu bar visibility setting.

Before the first CodexProfileLauncher request, check the application and profile directory paths on the card. Approve only paths you trust. Revoke approval from the card menu to stop polling. Opening a third-party launcher requires separate confirmation.

<p align="center">
  <img src="docs/images/editor.png" width="420" alt="Profile editor with a name field, 24 SF Symbols, and a field for entering another symbol name">
</p>

- **Customize a profile.** Click the card heading to rename the profile. Choose an icon from the palette or enter an SF Symbol name such as `book.fill`.
- **Hide a profile from the menu bar.** Turn off the switch in the top-right corner of its card. The limits still update in the main window.
- **Find a new profile.** After signing in, click the magnifying glass. If your Codex folder is elsewhere, click the folder with a plus sign and select a directory you trust.

*The screenshots use sample profiles and limits. The app interface is in Russian.*

## Installation

[Download GPT Limits 1.0.3 for Mac](https://github.com/gregkorneev/GPT-Limits/releases/download/v1.0.3/GPT-Limits-1.0.3.dmg) · [Release notes](https://github.com/gregkorneev/GPT-Limits/releases/tag/v1.0.3)

Requires macOS 26 or later on a Mac with Apple silicon or an Intel processor. To view your limits, install ChatGPT or Codex with a compatible, signed Codex CLI and sign in.

Open the DMG and drag GPT Limits to Applications. This build uses an ad hoc signature and hasn’t been notarized by Apple. macOS may block it on first launch. [Learn more from Apple](https://support.apple.com/en-us/102445).

### Build from source

To build locally, you’ll need **macOS 26 or later** and **Xcode 26 or later**.

1. On GitHub, choose **Code → Download ZIP** and extract the archive.
2. Open the project folder in Terminal and run the following command.

```sh
./scripts/local.sh
```

The script builds, signs, and launches the app locally. To launch it again, open the project folder in Finder, press **⌘⇧G**, and enter `.build/Build/Products/Debug/GPT Limits.app`.

## Open at login

In GPT Limits settings, turn on “Запускать при входе в macOS” (Open at login). If macOS requires approval, follow the link below the switch to System Settings.

## FAQ

**What happens when I close the window?**

Monitoring continues in the menu bar. Click a percentage and choose “Открыть GPT Limits” (Open GPT Limits). If you’ve hidden every profile, reopen the app in Finder.

**Why is there an exclamation mark next to a percentage?**

The latest refresh failed. Open the profile panel to see the error, check the last successful update, and try again.

**Where is my data stored?**

The Codex CLI handles authentication. GPT Limits keeps usage data in memory until you quit. Profile names, icons, display preferences, and paths to folders you add are saved locally on your Mac.

---

[Documentation](wiki/index.md) · [Build and test](wiki/build.md) · [How GPT Limits reads usage data](wiki/data.md)
