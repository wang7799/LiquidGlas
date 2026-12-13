# LiquidGlas - iOS Control Center Liquid Glass Effect

LiquidGlas is a Rootless iOS tweak (Theos) that applies a liquid-glass style treatment to the Control Center panel: corner radius, a subtle tinted border, an optional tint overlay, optional blur/gloss layers, and two small labels showing the current volume and brightness percentage.

## ✨ Features

- 🌊 **Liquid Glass Effect** — corner radius + tinted border + light tint overlay on the Control Center panel
- ⚙️ **Customizable Settings** — opacity, blur, gloss, corner radius, color tint, volume/brightness label toggles
- 🎨 **Color Tint Support** — custom hex color for the glass appearance
- 🌡️ **Heat / Power Aware** — event-driven overlays only redrawn when Control Center appears; heavy blur/gloss layers and the tint border are skipped in CPU-throttling or low-power mode
- 📊 **Volume & Brightness Labels** — small labels in the top-right of the panel show `声音 %d%%` / `亮度 %d%%`

## 📥 Installation

### Method 1: Cydia / Sileo / Zebra

Install the `.deb` package built with `make package` (or from a release) and reboot.

### Method 2: Direct Installation

1. Build the `.deb` package (see below).
2. Install using Cydia Impactor, Sileo, or Zebra.
3. Reboot your device after installation.

## ⚙️ Configuration Settings

| Setting | Type | Description | Default |
|---------|------|-------------|---------|
| Enable Liquid Glass | Boolean | Turn on/off the glass effect | ON |
| CPU Throttling | Boolean | Skip blur/gloss layers and tint border to reduce heat/power | ON |
| Low Power Mode | Boolean | Skip blur/gloss layers and tint border to save battery | OFF |
| Show Volume Percentage | Boolean | Show volume label in Control Center | ON |
| Show Brightness Percentage | Boolean | Show brightness label in Control Center | ON |
| Glass Opacity | Float 0–100 | Tint overlay alpha (max ~25% at 100) | 85 |
| Glass Blur | Float 0–50 | System blur layer (skipped in CPU-throttle / low-power mode) | 0 |
| Gloss Level | Float 0–100 | Gloss gradient layer (skipped in CPU-throttle / low-power mode) | 0 |
| Corner Radius | Float 0–100 | Rounded corner size | 25 |
| Color Tint | String | Hex color, e.g. `#2563eb` | `#2563eb` |

Defaults are not persisted; they are read fresh from `NSUserDefaults` on each presentation.

## 🔄 Troubleshooting

### Effect not appearing?

1. Ensure Control Center is enabled in Settings.
2. Reboot your device after installation.
3. Check that the tweak loaded via Cydia/Sileo/Zebra package list.

### Labels show `--`?

The volume and brightness values are read via `AudioServicesGetProperty` and `UIScreen valueForKey:@"brightness"` at present-time. If a read fails, the label shows `--`. Volume reading requires the audio property to be available on this device/iOS version.

## 📦 Build from Source

Requires Theos (`THEOS` environment variable pointing at your Theos installation).

```sh
export THEOS=/path/to/theos
make package
find release-debs -name "*.deb"
```

`build.sh` is a convenience wrapper; it does not set `THEOS` itself. There is no local compile check on Windows (Theos is not present), so builds must be verified on a Mac/Linux machine with Theos.

> ⚠️ **Build & Verification** — releases are built by GitHub Actions CI (`make package` on macOS). They have **not** been verified on a real device or a real iOS environment.

## 🔧 Technical Details

- Architecture: arm64 (iOS 14.0+)
- Framework Dependencies: UIKit, QuartzCore, AudioToolbox, Substrate
- Process Injection: ControlCenterSpringBoard
- Dynamic Library: LiquidGlas.dylib (single dylib; the old `BGRenderServer.dylib`, `BGWidgetRenderer.dylib`, and `LiquidGlass27` entries were removed)
- Implementation: event-driven. The tweak observes `UIControlCenterWillPresentNotification` and `UIControlCenterDidHideNotification`; no timers and no per-frame hooks. Overlays are rebuilt only on presentation.

## ⚠️ License

GPL-3.0 License (see LICENSE file for details).
