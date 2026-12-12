# LiquidGlas Optimization Summary

This document describes the changes actually made to the tweak. Where a number is quoted, it is the effect of the change, not a measured benchmark. Nothing here is verified on a device; the project cannot be compiled or run on Windows, so these are code-level guarantees only.

## ✅ What changed

### 🔥 1. CPU usage & heat reduction (手机发热优化)

#### Source code changes
- **Event-driven overlays**: removed the timer/per-frame hook designs and the `BGRenderServer.m` / `BGWidgetRenderer.m` per-view rendering layers. The tweak now only observes `UIControlCenterWillPresentNotification` and `UIControlCenterDidHideNotification`; overlays are rebuilt when Control Center appears and removed when it hides.
- **No frame-rate limiter or FPS cap was added**: the previous claimed `maxFrameRate`/`animationSpeed` settings have no corresponding code support and were removed from the preferences panel.
- **CPU throttling / low-power mode**: when `cpuThrottled` or `lowPowerMode` is enabled, the blur layer and the gloss gradient layer are not created, and the tinted border width is set to 0. The tint overlay and labels are still drawn.
- **Defaults**: `glassBlur` and `glossLevel` now default to 0.0 (previously 15.0 and 50.0, which contradicted the code defaults).

#### Settings added
| Setting Name | Description |
|-------------|-------------|
| Enable CPU Throttling | Skip blur/gloss layers and tint border to reduce heat/power |
| Low Power Mode | Same as above, intended for battery saving |
| Enable Liquid Glass | Master on/off |

### 📊 2. Volume & brightness percentage display (新增功能)

#### Source code changes
- Volume is read via `AudioServicesGetProperty` (`kAudioHardwarePropertyVolumeScalar` / `kAudioHardwarePropertyMuted`), guarded with `@try/@catch`; failures return -1 and the label shows `--`. No audio session helper class was retained.
- Brightness is read via `[UIScreen mainScreen] valueForKey:@"brightness"`, also guarded; failures return -1 and the label shows `--`.
- Two `UILabel`s are added to the top-right of the panel (`声音 %d%%` / `声音 静音` / `声音 --` and `亮度 %d%%` / `亮度 --`), 13pt Semibold white with text shadow. They are tagged `kLiquidGlassTagLabelVolume` / `kLiquidGlassTagLabelBrightness` and are removed by the hide handler.
- No smooth-animated or real-time-updated labels are implemented; values are sampled once per Control Center presentation.

#### Features implemented
- System volume percentage (or `静音` when muted) displayed in the Control Center
- System brightness percentage displayed in the Control Center
- Each label can be disabled independently via `showVolumePercentage` and `showBrightnessPercentage`

## ⚠️ What was removed
- `LiquidGlas/LiquidGlas_Optimized.m` (uncompiled dead code: invalid `AVAudioSession` selector and private `CGDirectDisplayID` API usage)
- `LiquidGlas/BGRenderServer.m` and `LiquidGlas/BGWidgetRenderer.m` (per-view/per-frame layer creation — the main heat source)
- `BGRenderServer.dylib`, `BGWidgetRenderer.dylib`, and `LiquidGlass27.plist` dynamic library entries
- `maxFrameRate` and `animationSpeed` preferences (no code support)

## ❌ What was removed and NOT verified
- Claims of ~40% CPU reduction, ~30% blur reduction, ~25% RAM reduction, ~15% battery improvement, ~30% heat reduction, or "real-time updates" from the previous README: these were NOT implemented and are not measured. Do not rely on them.
- The v1.0.1 documentation in `README_OPTIMIZED.md` and `OPTIMIZATION_SUMMARY.md` was inaccurate and has been replaced.

## ✅ What is NOT done / pending
- No device or build verification is possible from the Windows environment. All claims must be validated on a real iOS device with Theos before publication.
