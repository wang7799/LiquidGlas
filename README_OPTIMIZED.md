# LiquidGlas - iOS Control Center Liquid Glass Effect

## What this is

A Rootless iOS tweak built with Theos that applies a liquid-glass style treatment to the Control Center panel when it appears: rounded corners, a subtle tinted border, an optional tint overlay, optional blur/gloss layers, and two small labels showing current volume and brightness percentages.

## Honest performance notes

This tweak is intentionally light-weight:

- Event-driven: overlays are created only on `UIControlCenterWillPresentNotification` and removed on `UIControlCenterDidHideNotification`. There is **no timer** and **no per-frame hook**.
- No frame-rate cap, no FPS setting, no animation speed setting — the previous documentation claimed these exist; they do not.
- In **CPU throttling** or **Low Power Mode**, the blur layer and gloss gradient layer are skipped and the tinted border is set to zero width. The tint overlay and labels are still drawn.
- `glassBlur` and `glossLevel` default to 0.0, so the heaviest layers are off at install.
- Volume and brightness are read once per presentation (`AudioServicesGetProperty` and `UIScreen valueForKey:@"brightness"`, guarded with `@try/@catch`). If a read fails, the label shows `--`.

## What this is NOT

- It is not a real-time always-on widget; labels are sampled on Control Center presentation.
- It is not verified on a device. The previous README claimed measured ~40% CPU reduction, ~30% heat reduction, ~25% RAM savings, and ~15% battery improvement. **None of that was implemented or measured.** Treat these as aspirational only.
- Build/compilation requires Theos on a Mac/Linux machine. The project cannot be built on Windows.

## New in this revision

- Volume percentage label (`声音 %d%%`, `声音 静音` when muted)
- Brightness percentage label (`亮度 %d%%`)
- Independent toggles: `showVolumePercentage`, `showBrightnessPercentage`
- `cpuThrottled` and `lowPowerMode` settings that skip expensive layers
- Removed: `LiquidGlas_Optimized.m` (uncompiled dead code), `BGRenderServer.m` / `BGWidgetRenderer.m` (per-view/per-frame rendering), the old dynamic library entries, and the unsupported `maxFrameRate` / `animationSpeed` preferences

## Settings

See README.md for the full settings table.
