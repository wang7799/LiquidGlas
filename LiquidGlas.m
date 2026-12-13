//
// LiquidGlas - iOS Control Center Liquid Glass effect
// Event-driven (control center present/hide), no timers, no per-frame hooks.
// Heavy effects (blur/gloss/border) are skipped in low-power / throttled mode.

#import <UIKit/UIKit.h>
#import <substrate.h>
#import <QuartzCore/QuartzCore.h>
#import <AudioToolbox/AudioServices.h>

static const NSUInteger kLiquidGlassTagTint = 10001;
static const NSUInteger kLiquidGlassTagBlur = 10002;
static const NSUInteger kLiquidGlassTagGloss = 10003;
static const NSUInteger kLiquidGlassTagLabelVolume = 10004;
static const NSUInteger kLiquidGlassTagLabelBrightness = 10005;

#pragma mark - Preferences (read fresh each presentation, no caching)

static BOOL LiquidGlasReadBool(NSString *key, BOOL fallback) {
    id value = [[NSUserDefaults standardUserDefaults] objectForKey:key];
    if (value == nil) return fallback;
    return [value respondsToSelector:@selector(boolValue)] ? [value boolValue] : fallback;
}

static float LiquidGlasReadFloat(NSString *key, float fallback) {
    id value = [[NSUserDefaults standardUserDefaults] objectForKey:key];
    if (value == nil) return fallback;
    return [value respondsToSelector:@selector(floatValue)] ? [value floatValue] : fallback;
}

static NSString *LiquidGlasReadString(NSString *key, NSString *fallback) {
    id value = [[NSUserDefaults standardUserDefaults] objectForKey:key];
    return [value isKindOfClass:[NSString class]] ? value : fallback;
}

#pragma mark - Tint color parsing

static BOOL LiquidGlasParseTint(NSString *hex, float *outR, float *outG, float *outB) {
    if (hex == nil) return NO;
    NSString *clean = [hex stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if ([clean hasPrefix:@"#"]) clean = [clean substringFromIndex:1];
    if (clean.length != 6 && clean.length != 3) return NO;

    unsigned long value = 0;
    for (NSUInteger i = 0; i < clean.length; i++) {
        unichar c = [clean characterAtIndex:i];
        unsigned digit;
        if (c >= '0' && c <= '9') digit = (unsigned)(c - '0');
        else if (c >= 'a' && c <= 'f') digit = (unsigned)(c - 'a') + 10u;
        else if (c >= 'A' && c <= 'F') digit = (unsigned)(c - 'A') + 10u;
        else return NO;
        value = value * 16ul + (unsigned long)digit;
    }

    if (clean.length == 3) {
        *outR = (float)((value >> 8) & 0xF) / 15.0f;
        *outG = (float)((value >> 4) & 0xF) / 15.0f;
        *outB = (float)(value & 0xF) / 15.0f;
    } else {
        *outR = (float)((value >> 16) & 0xFF) / 255.0f;
        *outG = (float)((value >> 8) & 0xFF) / 255.0f;
        *outB = (float)(value & 0xFF) / 255.0f;
    }
    return YES;
}

#pragma mark - Volume / brightness reading (best effort, no per-frame work)

static float LiquidGlasSystemVolume(void) {
    // kAudioServicesPropertySystemSoundLevel is not declared by the iOS
    // SDK; define it locally (four-character code 'ssvl'), as done by
    // community iOS tweaks.
    static const AudioServicesPropertyID kLiquidGlassSoundLevel = 'ssvl';
    float volume = 0.0f;
    UInt32 size = sizeof(volume);
    @try {
        OSStatus status = AudioServicesGetProperty(kLiquidGlassSoundLevel, 0, NULL, &size, &volume);
        if (status == 0 && size == sizeof(volume) && volume >= 0.0f && volume <= 1.0f) {
            return volume;
        }
    } @catch (NSException *exception) {
        // fall through
    }
    return -1.0f;
}

static float LiquidGlasSystemBrightness() {
    @try {
        UIScreen *screen = [UIScreen mainScreen];
        id brightness = [screen valueForKey:@"brightness"];
        if ([brightness respondsToSelector:@selector(floatValue)]) {
            return [brightness floatValue];
        }
    } @catch (NSException *exception) {
        // fall through
    }
    return -1.0f;
}

#pragma mark - Overlay management

static void LiquidGlasRemoveTaggedOverlays(UIView *panel) {
    NSMutableArray<UIView *> *removable = [NSMutableArray array];
    for (UIView *sub in [panel subviews]) {
        if (sub.tag == kLiquidGlassTagTint || sub.tag == kLiquidGlassTagBlur ||
            sub.tag == kLiquidGlassTagGloss || sub.tag == kLiquidGlassTagLabelVolume ||
            sub.tag == kLiquidGlassTagLabelBrightness) {
            [removable addObject:sub];
        }
    }
    for (UIView *sub in removable) {
        [sub removeFromSuperview];
    }
}

#pragma mark - Control Center effect

@interface SpringBoard : UIApplication
@end

@interface SpringBoard (LiquidGlass)
- (void)applicationDidFinishLaunching:(UIApplication *)application;
- (void)liquidGlass_willPresentControlCenter:(NSNotification *)notification;
- (void)liquidGlass_didHideControlCenter:(NSNotification *)notification;
@end

@implementation SpringBoard (LiquidGlass)

- (void)applicationDidFinishLaunching:(UIApplication *)application {
    if (@available(iOS 14.0, *)) {
        [[NSNotificationCenter defaultCenter] addObserver:self
                                                     selector:@selector(liquidGlass_willPresentControlCenter:)
                                                         name:@"UIControlCenterWillPresentNotification"
                                                       object:nil];
        [[NSNotificationCenter defaultCenter] addObserver:self
                                                     selector:@selector(liquidGlass_didHideControlCenter:)
                                                         name:@"UIControlCenterDidHideNotification"
                                                       object:nil];
    }
}

- (void)liquidGlass_willPresentControlCenter:(NSNotification *)notification {
    UIView *panel = [notification object];
    if (![panel isKindOfClass:[UIView class]]) return;

    BOOL enabled = LiquidGlasReadBool(@"enableLiquidGlass", YES);
    BOOL throttled = LiquidGlasReadBool(@"cpuThrottled", YES);
    BOOL lowPower = LiquidGlasReadBool(@"lowPowerMode", NO);
    float cornerRadius = LiquidGlasReadFloat(@"cornerRadius", 25.0f);
    float opacity = LiquidGlasReadFloat(@"glassOpacity", 85.0f);
    float blur = LiquidGlasReadFloat(@"glassBlur", 0.0f);
    float gloss = LiquidGlasReadFloat(@"glossLevel", 0.0f);
    BOOL showVolume = LiquidGlasReadBool(@"showVolumePercentage", YES);
    BOOL showBrightness = LiquidGlasReadBool(@"showBrightnessPercentage", YES);
    NSString *tintHex = LiquidGlasReadString(@"colorTint", @"#2563eb");

    LiquidGlasRemoveTaggedOverlays(panel);

    if (!enabled) {
        panel.layer.cornerRadius = 0.0f;
        panel.layer.borderWidth = 0.0f;
        panel.layer.masksToBounds = NO;
        return;
    }

    cornerRadius = MAX(0.0f, MIN(cornerRadius, 100.0f));
    opacity = MAX(0.0f, MIN(opacity, 100.0f));

    float tintR = 0.149f, tintG = 0.392f, tintB = 0.922f;
    LiquidGlasParseTint(tintHex, &tintR, &tintG, &tintB);

    BOOL heavyEffectsAllowed = !throttled && !lowPower;

    panel.layer.cornerRadius = cornerRadius;
    panel.layer.masksToBounds = NO;
    panel.layer.borderWidth = (lowPower || throttled) ? 0.0f : 1.0f;
    if (panel.layer.borderWidth > 0.0f) {
        panel.layer.borderColor = [UIColor colorWithRed:tintR green:tintG blue:tintB alpha:0.35f].CGColor;
    }

    if (opacity > 0.0f) {
        UIView *tintView = [[UIView alloc] initWithFrame:panel.bounds];
        tintView.tag = kLiquidGlassTagTint;
        tintView.translatesAutoresizingMaskIntoConstraints = NO;
        tintView.userInteractionEnabled = NO;
        tintView.backgroundColor = [UIColor colorWithRed:tintR green:tintG blue:tintB alpha:(opacity / 100.0f) * 0.25f];
        tintView.layer.cornerRadius = cornerRadius;
        [panel addSubview:tintView];
    }

    if (blur > 0.0f && heavyEffectsAllowed) {
        UIBlurEffect *blurEffect = [UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemMaterialDark];
        UIVisualEffectView *blurView = [[UIVisualEffectView alloc] initWithEffect:blurEffect];
        blurView.tag = kLiquidGlassTagBlur;
        blurView.translatesAutoresizingMaskIntoConstraints = NO;
        blurView.userInteractionEnabled = NO;
        blurView.layer.cornerRadius = cornerRadius;
        blurView.layer.masksToBounds = YES;
        [panel addSubview:blurView];
    }

    if (gloss > 0.0f && heavyEffectsAllowed) {
        UIView *glossView = [[UIView alloc] initWithFrame:panel.bounds];
        glossView.tag = kLiquidGlassTagGloss;
        glossView.translatesAutoresizingMaskIntoConstraints = NO;
        glossView.userInteractionEnabled = NO;
        CAGradientLayer *gradient = [CAGradientLayer layer];
        gradient.frame = glossView.bounds;
        gradient.colors = @[
            (id)[UIColor colorWithWhite:1.0 alpha:MIN((gloss / 100.0f) * 0.18f, 0.18f)].CGColor,
            (id)[UIColor colorWithWhite:1.0 alpha:0.0].CGColor
        ];
        gradient.startPoint = CGPointMake(0.5f, 0.0f);
        gradient.endPoint = CGPointMake(0.5f, 1.0f);
        gradient.cornerRadius = cornerRadius;
        gradient.masksToBounds = YES;
        [glossView.layer insertSublayer:gradient atIndex:0];
        [panel addSubview:glossView];
    }

    CGFloat labelX = MAX(panel.bounds.size.width - 116.0f, 8.0f);
    CGFloat labelY = 8.0f;

    if (showVolume) {
        float volume = LiquidGlasSystemVolume();
        UILabel *label = [[UILabel alloc] init];
        label.tag = kLiquidGlassTagLabelVolume;
        label.translatesAutoresizingMaskIntoConstraints = NO;
        label.textAlignment = NSTextAlignmentRight;
        label.font = [UIFont systemFontOfSize:13 weight:UIFontWeightSemibold];
        label.textColor = [UIColor whiteColor];
        label.shadowColor = [UIColor colorWithWhite:0.0 alpha:0.6f];
        label.shadowOffset = CGSizeMake(0.0f, 1.0f);
        if (volume >= 0.0f) {
            label.text = [NSString stringWithFormat:@"声音 %d%%", (int)lroundf(volume * 100.0f)];
        } else {
            label.text = @"声音 --";
        }
        [panel addSubview:label];
        NSLayoutConstraint *leadingConstraint = [label.leadingAnchor constraintEqualToAnchor:panel.leadingAnchor constant:labelX];
        NSLayoutConstraint *trailingConstraint = [label.trailingAnchor constraintEqualToAnchor:panel.trailingAnchor constant:-8.0f];
        NSLayoutConstraint *topConstraint = [label.topAnchor constraintEqualToAnchor:panel.topAnchor constant:labelY];
        NSLayoutConstraint *heightConstraint = [label.heightAnchor constraintEqualToConstant:22.0f];
        leadingConstraint.active = YES;
        trailingConstraint.active = YES;
        topConstraint.active = YES;
        heightConstraint.active = YES;
        labelY += 26.0f;
    }

    if (showBrightness) {
        float brightness = LiquidGlasSystemBrightness();
        UILabel *label = [[UILabel alloc] init];
        label.tag = kLiquidGlassTagLabelBrightness;
        label.translatesAutoresizingMaskIntoConstraints = NO;
        label.textAlignment = NSTextAlignmentRight;
        label.font = [UIFont systemFontOfSize:13 weight:UIFontWeightSemibold];
        label.textColor = [UIColor whiteColor];
        label.shadowColor = [UIColor colorWithWhite:0.0 alpha:0.6f];
        label.shadowOffset = CGSizeMake(0.0f, 1.0f);
        label.text = (brightness >= 0.0f)
                    ? [NSString stringWithFormat:@"亮度 %d%%", (int)lroundf(brightness * 100.0f)]
                    : @"亮度 --";
        [panel addSubview:label];
        NSLayoutConstraint *leadingConstraint = [label.leadingAnchor constraintEqualToAnchor:panel.leadingAnchor constant:labelX];
        NSLayoutConstraint *trailingConstraint = [label.trailingAnchor constraintEqualToAnchor:panel.trailingAnchor constant:-8.0f];
        NSLayoutConstraint *topConstraint = [label.topAnchor constraintEqualToAnchor:panel.topAnchor constant:labelY];
        NSLayoutConstraint *heightConstraint = [label.heightAnchor constraintEqualToConstant:22.0f];
        leadingConstraint.active = YES;
        trailingConstraint.active = YES;
        topConstraint.active = YES;
        heightConstraint.active = YES;
    }
}

- (void)liquidGlass_didHideControlCenter:(NSNotification *)notification {
    UIView *panel = [notification object];
    if (![panel isKindOfClass:[UIView class]]) return;
    LiquidGlasRemoveTaggedOverlays(panel);
    panel.layer.cornerRadius = 0.0f;
    panel.layer.borderWidth = 0.0f;
    panel.layer.masksToBounds = NO;
}

@end

