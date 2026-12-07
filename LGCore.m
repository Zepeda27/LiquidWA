// LiquidWA 2.0 — núcleo
// Por AZA

#import "LGCore.h"
#import <objc/runtime.h>
#import <objc/message.h>

NSString *const LGPrefsChangedNotification = @"LGWAPrefsChangedNotification";
NSString *const LGSettingsVisibilityNotification = @"LGWASettingsVisibilityNotification";

@implementation LGWeakBox
@end

#pragma mark - Ajustes

static NSUInteger sVersion = 1;
static NSDictionary *sValues;
static NSArray<NSString *> *sExcluded;
static NSMutableDictionary<NSString *, UIColor *> *sColorCache;

@implementation LGPrefs

+ (NSDictionary *)defaults {
    return @{
        LGK_ENABLED: @YES,
        LGK_NATIVE: @YES,
        LGK_CLEAR: @NO,
        LGK_BORDERS: @YES,
        LGK_SHADOW: @YES,
        LGK_OPACITY: @0.0,
        LGK_BLUR: @0.25,
        LGK_TINT: @"",
        LGK_RADIUS: @22,
        LGK_SPACING: @8,
        LGK_THEME: @0,
        LGK_BG_TOP: @"#D4EEDC",
        LGK_BG_BOTTOM: @"#86C49E",
        LGK_ANIMATED: @NO,
        LGK_GRADIENT: @YES,
        LGK_CARDS: @YES,
        LGK_CHIPS: @YES,
        LGK_GROUPED: @YES,
        LGK_BARS: @YES,
        LGK_TAB: @YES,
        LGK_SEARCH: @YES,
        LGK_CHAT_BUBBLES: @YES,
        LGK_CHAT_COMPOSER: @YES,
        LGK_CHAT_BG: @NO,
        LGK_REPLACE_BUBBLES: @YES,
        LGK_BUBBLE_TAIL: @YES,
        LGK_BUBBLE_GRADIENT: @NO,
        LGK_MOTION_SHEEN: @YES,
        LGK_AURORA: @NO,
        LGK_AUTO_THEME: @NO,
        LGK_UNREAD_GLOW: @YES,
        LGK_FLOAT_AUTOHIDE: @YES,
        LGK_BUBBLE_SCALE: @1.0,
        LGK_BUBBLE_RADIUS: @18,
        LGK_BUBBLE_KEEP: @0.35,
        LGK_MY_BUBBLE: @"theme",
        LGK_OTHER_BUBBLE: @"",
        LGK_FLOAT_BUTTON: @YES,
        LGK_FLOAT_POS: @"",
        LGK_SHAKE: @YES,
        LGK_EXCLUDE: @"",
    };
}

+ (void)reload {
    NSUserDefaults *d = NSUserDefaults.standardUserDefaults;
    NSDictionary *defs = [self defaults];
    NSMutableDictionary *vals = [NSMutableDictionary dictionaryWithCapacity:defs.count];
    for (NSString *k in defs) vals[k] = [d objectForKey:k] ?: defs[k];
    sValues = vals;

    NSMutableArray *words = [NSMutableArray array];
    for (NSString *p in [[self stringFor:LGK_EXCLUDE] componentsSeparatedByString:@","]) {
        NSString *t = [p stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
        if (t.length) [words addObject:t];
    }
    sExcluded = words;
    sColorCache = [NSMutableDictionary dictionary];
    sVersion++;
}

+ (NSUInteger)version { return sVersion; }
+ (BOOL)boolFor:(NSString *)key { return [sValues[key] boolValue]; }
+ (CGFloat)floatFor:(NSString *)key { return [sValues[key] doubleValue]; }

+ (NSString *)stringFor:(NSString *)key {
    id v = sValues[key];
    return [v isKindOfClass:NSString.class] ? v : @"";
}

+ (UIColor *)colorFor:(NSString *)key {
    NSString *hex = [self stringFor:key];
    if (!hex.length) return nil;
    if ([hex isEqualToString:@"theme"]) return LGAccentColor();
    UIColor *c = sColorCache[key];
    if (!c) {
        c = LGColorFromHex(hex);
        if (c) sColorCache[key] = c;
    }
    return c;
}

+ (NSInteger)theme {
    if ([sValues[LGK_AUTO_THEME] boolValue]) return LGAutoThemeIndex();
    NSInteger t = [sValues[LGK_THEME] integerValue];
    return (t < 0 || t > 6) ? 0 : t;
}

+ (NSArray<NSString *> *)excludedKeywords { return sExcluded ?: @[]; }

+ (void)savePref:(id)value forKey:(NSString *)key notify:(BOOL)notify {
    [NSUserDefaults.standardUserDefaults setObject:value forKey:key];
    [self reload];
    if (notify) [self notifyChanged];
}

+ (void)notifyChanged {
    dispatch_async(dispatch_get_main_queue(), ^{
        [NSNotificationCenter.defaultCenter postNotificationName:LGPrefsChangedNotification object:nil];
    });
}

+ (void)resetAll {
    NSUserDefaults *d = NSUserDefaults.standardUserDefaults;
    for (NSString *k in [self defaults]) [d removeObjectForKey:k];
    [self reload];
    [self notifyChanged];
}

+ (NSArray<NSString *> *)themeKeys {
    NSMutableArray *keys = [[self defaults].allKeys mutableCopy];
    [keys removeObjectsInArray:@[LGK_ENABLED, LGK_EXCLUDE, LGK_FLOAT_POS, LGK_FLOAT_BUTTON, LGK_SHAKE]];
    return keys;
}

+ (NSString *)exportTheme {
    NSMutableDictionary *out = [NSMutableDictionary dictionary];
    for (NSString *k in [self themeKeys]) out[[k stringByReplacingOccurrencesOfString:@"LGWA_" withString:@""]] = sValues[k];
    NSData *json = [NSJSONSerialization dataWithJSONObject:out options:0 error:nil];
    return [@"LIQUIDWA1:" stringByAppendingString:[json base64EncodedStringWithOptions:0]];
}

+ (BOOL)importTheme:(NSString *)code {
    code = [code stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    if (![code hasPrefix:@"LIQUIDWA1:"]) return NO;
    NSData *data = [[NSData alloc] initWithBase64EncodedString:[code substringFromIndex:10] options:0];
    NSDictionary *dict = data ? [NSJSONSerialization JSONObjectWithData:data options:0 error:nil] : nil;
    if (![dict isKindOfClass:NSDictionary.class]) return NO;
    NSDictionary *defs = [self defaults];
    NSUserDefaults *d = NSUserDefaults.standardUserDefaults;
    for (NSString *k in [self themeKeys]) {
        id v = dict[[k stringByReplacingOccurrencesOfString:@"LGWA_" withString:@""]];
        BOOL okString = [v isKindOfClass:NSString.class] && [defs[k] isKindOfClass:NSString.class];
        BOOL okNumber = [v isKindOfClass:NSNumber.class] && [defs[k] isKindOfClass:NSNumber.class];
        if (okString || okNumber) [d setObject:v forKey:k];
    }
    [self reload];
    [self notifyChanged];
    return YES;
}

@end

#pragma mark - Colores

UIColor *LGColorFromHex(NSString *hex) {
    NSString *h = [[hex stringByReplacingOccurrencesOfString:@"#" withString:@""] uppercaseString];
    if (h.length != 6) return nil;
    unsigned int v = 0;
    if (![[NSScanner scannerWithString:h] scanHexInt:&v]) return nil;
    return [UIColor colorWithRed:((v >> 16) & 0xFF) / 255.0 green:((v >> 8) & 0xFF) / 255.0 blue:(v & 0xFF) / 255.0 alpha:1];
}

NSString *LGHexFromColor(UIColor *color) {
    CGFloat r = 0, g = 0, b = 0, a = 0;
    if (![color getRed:&r green:&g blue:&b alpha:&a]) {
        CGFloat w = 0;
        [color getWhite:&w alpha:&a];
        r = g = b = w;
    }
    int R = (int)lround(MIN(MAX(r, 0), 1) * 255), G = (int)lround(MIN(MAX(g, 0), 1) * 255), B = (int)lround(MIN(MAX(b, 0), 1) * 255);
    return [NSString stringWithFormat:@"#%02X%02X%02X", R, G, B];
}

NSArray<NSString *> *LGPaletteHexes(void) {
    return @[@"#FFFFFF", @"#34C759", @"#30D5C8", @"#64D2FF", @"#0A84FF", @"#5E5CE6",
             @"#AF52DE", @"#FF2D55", @"#FF3B30", @"#FF9F0A", @"#FFD60A", @"#A2845E", @"#8E8E93", @"#000000"];
}

NSArray<NSString *> *LGThemeNames(void) {
    return @[@"Verde", @"Océano", @"Morado", @"Neutro", @"Atardecer", @"Personalizado", @"OLED"];
}

static const uint32_t kTop[]        = {0xD4EEDC, 0xD9E8F8, 0xE9DDF7, 0xF2F2F7, 0xFCE1CC};
static const uint32_t kBottom[]     = {0x86C49E, 0x8DB6E4, 0xB59CDB, 0xC9C9CF, 0xE8A0AE};
static const uint32_t kTopDark[]    = {0x12352A, 0x0D1D33, 0x221236, 0x1C1C1E, 0x33170F};
static const uint32_t kBottomDark[] = {0x03110A, 0x030A16, 0x0B0516, 0x000000, 0x140608};
static const uint32_t kAccent[]     = {0x34C759, 0x0A84FF, 0xAF52DE, 0x8E8E93, 0xFF9F0A};
static const uint32_t kAccent2[]    = {0x30D5C8, 0x64D2FF, 0xFF6FD8, 0xD1D1D6, 0xFF375F};

static UIColor *LGRGB(uint32_t h) {
    return [UIColor colorWithRed:((h >> 16) & 0xFF) / 255.0 green:((h >> 8) & 0xFF) / 255.0 blue:(h & 0xFF) / 255.0 alpha:1];
}

static UIColor *LGDarken(UIColor *c, CGFloat factor) {
    CGFloat h, s, b, a;
    if ([c getHue:&h saturation:&s brightness:&b alpha:&a]) return [UIColor colorWithHue:h saturation:s brightness:b * factor alpha:a];
    return c;
}

NSInteger LGAutoThemeIndex(void) {
    NSInteger h = [NSCalendar.currentCalendar component:NSCalendarUnitHour fromDate:NSDate.date];
    if (h >= 6 && h < 11) return 1;    // mañana: Océano
    if (h >= 11 && h < 17) return 0;   // tarde: Verde
    if (h >= 17 && h < 20) return 4;   // atardecer
    if (h >= 20 && h < 23) return 2;   // noche: Morado
    return 6;                          // madrugada: OLED
}

NSArray<UIColor *> *LGThemeColors(NSInteger t, BOOL dark) {
    if (t == 6) {
        // OLED: negro puro (ahorra batería) con un toque de color para que el vidrio brille
        if (dark) return @[UIColor.blackColor, UIColor.blackColor, LGRGB(0x30D5C8), LGRGB(0x5E5CE6)];
        return @[LGRGB(0x1C1C1E), UIColor.blackColor, LGRGB(0x30D5C8), LGRGB(0x5E5CE6)];
    }
    if (t == 5) {
        UIColor *top = LGC(LGK_BG_TOP) ?: LGRGB(kTop[0]);
        UIColor *bottom = LGC(LGK_BG_BOTTOM) ?: LGRGB(kBottom[0]);
        if (dark) return @[LGDarken(top, 0.30), LGDarken(bottom, 0.12), bottom, top];
        return @[top, bottom, bottom, top];
    }
    if (t < 0 || t > 4) t = 0;
    return @[LGRGB(dark ? kTopDark[t] : kTop[t]), LGRGB(dark ? kBottomDark[t] : kBottom[t]), LGRGB(kAccent[t]), LGRGB(kAccent2[t])];
}

UIColor *LGAccentColor(void) {
    NSInteger t = LGPrefs.theme;
    if (t == 5) return LGC(LGK_BG_BOTTOM) ?: LGRGB(kAccent[0]);
    if (t == 6) return LGRGB(0x30D5C8);
    return LGRGB(kAccent[t]);
}

#pragma mark - Burbuja con colita

// Burbuja redondeada con colita propia de LiquidWA (coordenadas del vidrio)
UIBezierPath *LGBubblePathWithTail(CGRect r, CGFloat radius, BOOL right) {
    radius = MIN(radius, MIN(r.size.width, r.size.height) / 2);
    UIBezierPath *p = [UIBezierPath bezierPathWithRoundedRect:r cornerRadius:radius];
    CGFloat by = CGRectGetMaxY(r);
    UIBezierPath *t = [UIBezierPath bezierPath];
    if (!right) {
        CGFloat bx = CGRectGetMinX(r);
        // mismo sentido de giro que el rectángulo para que se sumen
        [t moveToPoint:CGPointMake(bx + 2, by - 18)];
        [t addLineToPoint:CGPointMake(bx + 18, by - 0.5)];
        [t addQuadCurveToPoint:CGPointMake(bx - 6, by + 0.5) controlPoint:CGPointMake(bx + 3, by + 1)];
        [t addQuadCurveToPoint:CGPointMake(bx + 2, by - 18) controlPoint:CGPointMake(bx + 1, by - 5)];
    } else {
        CGFloat bx = CGRectGetMaxX(r);
        [t moveToPoint:CGPointMake(bx - 2, by - 18)];
        [t addQuadCurveToPoint:CGPointMake(bx + 6, by + 0.5) controlPoint:CGPointMake(bx - 1, by - 5)];
        [t addQuadCurveToPoint:CGPointMake(bx - 18, by - 0.5) controlPoint:CGPointMake(bx - 3, by + 1)];
    }
    [t closePath];
    [p appendPath:t];
    p.usesEvenOddFillRule = NO;
    return p;
}

#pragma mark - Sistema

BOOL LGSystemIsAtLeast26(void) {
    static BOOL r; static dispatch_once_t once;
    dispatch_once(&once, ^{
        r = [NSProcessInfo.processInfo isOperatingSystemAtLeastVersion:(NSOperatingSystemVersion){26, 0, 0}];
    });
    return r;
}

BOOL LGNativeGlassAvailable(void) {
    Class g = NSClassFromString(@"UIGlassEffect");
    return g && [g respondsToSelector:NSSelectorFromString(@"effectWithStyle:")];
}

static UIVisualEffect *LGMakeGlassEffect(UIColor *tint) {
    Class g = NSClassFromString(@"UIGlassEffect");
    NSInteger style = LGB(LGK_CLEAR) ? 1 : 0; // 0 = regular · 1 = claro
    id effect = ((id (*)(id, SEL, NSInteger))objc_msgSend)(g, NSSelectorFromString(@"effectWithStyle:"), style);
    SEL setTint = NSSelectorFromString(@"setTintColor:");
    if (tint && [effect respondsToSelector:setTint]) ((void (*)(id, SEL, id))objc_msgSend)(effect, setTint, tint);
    return effect;
}

static void LGApplyCornerConfiguration(UIView *v, CGFloat r, BOOL capsule) {
    SEL setter = NSSelectorFromString(@"setCornerConfiguration:");
    if (![v respondsToSelector:setter]) return;
    Class cc = NSClassFromString(@"UICornerConfiguration");
    Class cr = NSClassFromString(@"UICornerRadius");
    if (!cc) return;
    id conf = nil;
    SEL capsuleSel = NSSelectorFromString(@"capsuleConfiguration");
    SEL uniformSel = NSSelectorFromString(@"configurationWithUniformRadius:");
    SEL fixedSel = NSSelectorFromString(@"fixedRadius:");
    if (capsule && [cc respondsToSelector:capsuleSel]) {
        conf = ((id (*)(id, SEL))objc_msgSend)(cc, capsuleSel);
    } else if (cr && [cr respondsToSelector:fixedSel] && [cc respondsToSelector:uniformSel]) {
        id radius = ((id (*)(id, SEL, CGFloat))objc_msgSend)(cr, fixedSel, r);
        conf = ((id (*)(id, SEL, id))objc_msgSend)(cc, uniformSel, radius);
    }
    if (conf) ((void (*)(id, SEL, id))objc_msgSend)(v, setter, conf);
}

#pragma mark - Jerarquía

UIViewController *LGViewControllerForView(UIView *v) {
    UIResponder *r = v;
    while (r && ![r isKindOfClass:UIViewController.class]) r = r.nextResponder;
    return (UIViewController *)r;
}

NSArray<UIWindow *> *LGAllWindows(void) {
    NSMutableArray *out = [NSMutableArray array];
    for (UIScene *scene in UIApplication.sharedApplication.connectedScenes) {
        if ([scene isKindOfClass:UIWindowScene.class]) [out addObjectsFromArray:((UIWindowScene *)scene).windows];
    }
    return out;
}

UIViewController *LGTopViewController(void) {
    UIWindow *key = nil;
    for (UIWindow *w in LGAllWindows()) if (w.isKeyWindow) { key = w; break; }
    if (!key) key = LGAllWindows().firstObject;
    UIViewController *vc = key.rootViewController;
    while (vc.presentedViewController && !vc.presentedViewController.isBeingDismissed) vc = vc.presentedViewController;
    return vc;
}

#pragma mark - Exclusiones

static char kLGExclKey;

static BOOL LGComputeExcluded(UIView *v) {
    NSString *cn = NSStringFromClass(v.class);
    if ([cn hasPrefix:@"_UI"] || [cn hasPrefix:@"LG"] || [cn hasPrefix:@"UIKeyboard"]) return YES;

    NSString *wn = v.window ? NSStringFromClass(v.window.class) : @"";
    if ([wn containsString:@"Keyboard"] || [wn containsString:@"TextEffects"]) return YES;

    UIViewController *vc = LGViewControllerForView(v);
    for (UIViewController *p = vc; p; p = p.parentViewController) {
        NSString *pn = NSStringFromClass(p.class);
        if ([p isKindOfClass:UIAlertController.class] || [pn hasPrefix:@"LG"] ||
            [pn hasPrefix:@"_UI"] || [pn containsString:@"UIActivity"] ||
            [pn containsString:@"ContextMenu"]) return YES;
    }

    NSString *vcn = vc ? NSStringFromClass(vc.class) : @"";
    static NSArray *builtin;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        builtin = @[@"Keyboard", @"Emoji", @"Sticker", @"Camera", @"Alert"];
    });
    for (NSArray *list in @[builtin, LGPrefs.excludedKeywords]) {
        for (NSString *kw in list) {
            if ([cn rangeOfString:kw options:NSCaseInsensitiveSearch].location != NSNotFound) return YES;
            if ([vcn rangeOfString:kw options:NSCaseInsensitiveSearch].location != NSNotFound) return YES;
        }
    }
    return NO;
}

BOOL LGIsExcluded(UIView *v) {
    if (!v) return YES;
    NSUInteger ver = LGPrefs.version;
    NSNumber *c = objc_getAssociatedObject(v, &kLGExclKey);
    if (c && (c.unsignedIntegerValue >> 1) == ver) return (c.unsignedIntegerValue & 1) != 0;
    BOOL r = LGComputeExcluded(v);
    if (v.window) objc_setAssociatedObject(v, &kLGExclKey, @((ver << 1) | (r ? 1 : 0)), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    return r;
}

#pragma mark - LGGlassView

static const CACornerMask kAllCorners = kCALayerMinXMinYCorner | kCALayerMaxXMinYCorner | kCALayerMinXMaxYCorner | kCALayerMaxXMaxYCorner;

/// Máscara con forma de trazado (para burbujas dibujadas con CAShapeLayer)
@interface LGShapeMaskView : UIView
@property (nonatomic, strong) UIBezierPath *path;
@end

@implementation LGShapeMaskView
+ (Class)layerClass { return CAShapeLayer.class; }
- (void)setPath:(UIBezierPath *)path {
    _path = path;
    CAShapeLayer *l = (CAShapeLayer *)self.layer;
    l.fillColor = UIColor.blackColor.CGColor;
    l.path = path.CGPath;
}
@end

@implementation LGGlassView {
    UIVisualEffectView *_blur;   // desenfoque extra (debajo)
    UIVisualEffectView *_fx;     // vidrio
    UIView *_tint;               // opacidad / color
    CAGradientLayer *_tintGrad;  // degradado del tema (opcional)
    UIView *_sheenClip;          // recorte del brillo
    UIView *_sheenView;          // brillo (se mueve con el giro del iPhone)
    CAGradientLayer *_sheen;
    NSUInteger _ver;
    CGFloat _lastRadius;
}

- (instancetype)initWithFrame:(CGRect)frame {
    if ((self = [super initWithFrame:frame])) {
        self.userInteractionEnabled = NO;
        self.clipsToBounds = YES;
        self.backgroundColor = UIColor.clearColor;
        self.layer.cornerCurve = kCACornerCurveContinuous;
        _cornerMask = kAllCorners;
        _maskTransform = CGAffineTransformIdentity;
        _lastRadius = -1;

        _blur = [[UIVisualEffectView alloc] initWithEffect:[UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemUltraThinMaterial]];
        [self addSubview:_blur];

        _fx = [[UIVisualEffectView alloc] initWithEffect:nil];
        _fx.clipsToBounds = YES;
        _fx.layer.cornerCurve = kCACornerCurveContinuous;
        [self addSubview:_fx];

        _tint = [UIView new];
        [self addSubview:_tint];

        _tintGrad = [CAGradientLayer layer];
        _tintGrad.startPoint = CGPointMake(0, 0);
        _tintGrad.endPoint = CGPointMake(1, 1);
        [_tint.layer addSublayer:_tintGrad];

        _sheenClip = [UIView new];
        _sheenClip.clipsToBounds = YES;
        _sheenClip.userInteractionEnabled = NO;
        [self addSubview:_sheenClip];
        _sheenView = [UIView new];
        [_sheenClip addSubview:_sheenView];
        _sheen = [CAGradientLayer layer];
        _sheen.startPoint = CGPointMake(0, 0);
        _sheen.endPoint = CGPointMake(1, 1);
        _sheen.locations = @[@0, @0.5, @1];
        [_sheenView.layer addSublayer:_sheen];

        [self refresh];
    }
    return self;
}

- (void)setCapsule:(BOOL)v { if (_capsule != v) { _capsule = v; _lastRadius = -1; [self setNeedsLayout]; } }
- (void)setSquare:(BOOL)v { if (_square != v) { _square = v; _lastRadius = -1; [self setNeedsLayout]; } }
- (void)setFixedRadius:(CGFloat)v { if (_fixedRadius != v) { _fixedRadius = v; _lastRadius = -1; [self setNeedsLayout]; } }
- (void)setCornerMask:(CACornerMask)v { if (_cornerMask != v) { _cornerMask = v; _lastRadius = -1; [self setNeedsLayout]; } }
- (void)setHighlighted:(BOOL)v { if (_highlighted != v) { _highlighted = v; [self refresh]; } }

- (BOOL)isShaped { return _maskImage != nil || _maskPath != nil; }

- (void)setMaskImage:(UIImage *)img {
    if (img == _maskImage) return;
    _maskImage = img;
    _lastRadius = -1;
    [self refresh];
    [self setNeedsLayout];
}

- (void)setMaskPath:(UIBezierPath *)path {
    if (path == _maskPath || (path && _maskPath && CGPathEqualToPath(path.CGPath, _maskPath.CGPath))) return;
    _maskPath = path;
    _lastRadius = -1;
    [self refresh];
    [self setNeedsLayout];
}

- (void)setMaskTransform:(CGAffineTransform)t {
    if (CGAffineTransformEqualToTransform(t, _maskTransform)) return;
    _maskTransform = t;
    [self setNeedsLayout];
}

// Cada vista con efecto necesita su propia máscara (si no, el vidrio se rompe)
- (void)applyShapeMaskTo:(UIView *)v {
    if (![self isShaped]) { v.maskView = nil; return; }
    UIView *m = v.maskView;
    if (_maskImage) {
        UIImageView *iv = [m isKindOfClass:UIImageView.class] ? (UIImageView *)m : nil;
        if (!iv) { iv = [UIImageView new]; iv.contentMode = UIViewContentModeScaleToFill; v.maskView = iv; }
        if (iv.image != _maskImage) iv.image = _maskImage;
        iv.transform = CGAffineTransformIdentity;
        iv.frame = v.bounds;
        iv.transform = _maskTransform;
    } else {
        LGShapeMaskView *sv = [m isKindOfClass:LGShapeMaskView.class] ? (LGShapeMaskView *)m : nil;
        if (!sv) { sv = [LGShapeMaskView new]; v.maskView = sv; }
        sv.frame = v.bounds;
        if (sv.path != _maskPath) sv.path = _maskPath;
    }
}

- (void)setBorderColorOverride:(UIColor *)c {
    if (c == _borderColorOverride || [c isEqual:_borderColorOverride]) return;
    _borderColorOverride = c;
    [self refresh];
}

- (void)setGradientTint:(BOOL)v {
    if (_gradientTint == v) return;
    _gradientTint = v;
    [self refresh];
}

- (void)updateMotion {
    BOOL want = LGB(LGK_MOTION_SHEEN) && !_sheenClip.hidden;
    if (want == (_sheenView.motionEffects.count > 0)) return;
    if (!want) {
        for (UIMotionEffect *m in _sheenView.motionEffects.copy) [_sheenView removeMotionEffect:m];
        return;
    }
    UIInterpolatingMotionEffect *x = [[UIInterpolatingMotionEffect alloc] initWithKeyPath:@"center.x" type:UIInterpolatingMotionEffectTypeTiltAlongHorizontalAxis];
    x.minimumRelativeValue = @(-28); x.maximumRelativeValue = @(28);
    UIInterpolatingMotionEffect *y = [[UIInterpolatingMotionEffect alloc] initWithKeyPath:@"center.y" type:UIInterpolatingMotionEffectTypeTiltAlongVerticalAxis];
    y.minimumRelativeValue = @(-22); y.maximumRelativeValue = @(22);
    UIMotionEffectGroup *g = [UIMotionEffectGroup new];
    g.motionEffects = @[x, y];
    [_sheenView addMotionEffect:g];
}

- (void)setTintOverride:(UIColor *)c {
    if (c == _tintOverride || [c isEqual:_tintOverride]) return;
    _tintOverride = c;
    [self refresh];
}

- (CGFloat)currentRadius {
    CGFloat h = self.bounds.size.height;
    if (self.capsule) return h / 2;
    if (self.square && self.cornerMask == kAllCorners) return 0;
    CGFloat r = self.fixedRadius > 0 ? self.fixedRadius : LGF(LGK_RADIUS);
    return MIN(r, h / 2);
}

- (void)refresh {
    _ver = LGPrefs.version;
    BOOL dark = self.traitCollection.userInterfaceStyle == UIUserInterfaceStyleDark;
    BOOL native = LGB(LGK_NATIVE) && LGNativeGlassAvailable();
    CGFloat opacity = LGF(LGK_OPACITY);
    CGFloat blur = LGF(LGK_BLUR);
    UIColor *color = self.tintOverride ?: LGC(LGK_TINT);

    if (native) {
        UIColor *glassTint = color ? [color colorWithAlphaComponent:0.25 + opacity * 0.5] : nil;
        _fx.effect = LGMakeGlassEffect(glassTint);
        _fx.alpha = 1;
        _blur.hidden = blur < 0.01;
        _blur.alpha = blur;
    } else {
        _fx.effect = [UIBlurEffect effectWithStyle:blur > 0.6 ? UIBlurEffectStyleSystemThinMaterial
                                                              : UIBlurEffectStyleSystemUltraThinMaterial];
        _fx.alpha = 0.35 + 0.65 * blur;
        _blur.hidden = YES;
    }

    // Sin color por defecto: la capa solo aparece si subes la opacidad o eliges un color
    CGFloat a;
    UIColor *base;
    if (color) {
        base = color;
        a = native ? opacity * 0.45 : 0.18 + opacity * 0.6;
    } else {
        base = dark ? UIColor.blackColor : UIColor.whiteColor;
        a = opacity * 0.85;
    }
    if (self.highlighted) a = MIN(a + 0.15, 1);
    _tint.backgroundColor = [base colorWithAlphaComponent:a];
    if (self.highlighted && !color) _tint.backgroundColor = [UIColor colorWithWhite:dark ? 1 : 0.5 alpha:MAX(a, 0.15)];

    // Degradado del tema (burbujas)
    _tintGrad.hidden = !self.gradientTint;
    if (self.gradientTint) {
        NSArray<UIColor *> *tc = LGThemeColors(LGPrefs.theme, dark);
        CGFloat ga = 0.30 + opacity * 0.45;
        _tintGrad.colors = @[(id)[tc[3] colorWithAlphaComponent:ga].CGColor, (id)[tc[2] colorWithAlphaComponent:ga].CGColor];
        _tint.backgroundColor = UIColor.clearColor;
    }

    _sheen.colors = @[(id)[UIColor colorWithWhite:1 alpha:dark ? 0.10 : 0.30].CGColor,
                      (id)[UIColor colorWithWhite:1 alpha:0].CGColor,
                      (id)[UIColor colorWithWhite:1 alpha:dark ? 0.04 : 0.12].CGColor];
    _sheenClip.hidden = !LGB(LGK_BORDERS);
    [self updateMotion];
    self.layer.borderWidth = (LGB(LGK_BORDERS) && ![self isShaped]) ? 0.75 : 0;
    self.layer.borderColor = [UIColor colorWithWhite:1 alpha:dark ? 0.16 : 0.55].CGColor;
    if (self.borderColorOverride && ![self isShaped]) {
        self.layer.borderWidth = 1.3;
        self.layer.borderColor = [self.borderColorOverride colorWithAlphaComponent:0.85].CGColor;
    }
    _lastRadius = -1;
}

- (void)layoutSubviews {
    [super layoutSubviews];
    if (_ver != LGPrefs.version) [self refresh];

    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    CGRect b = self.bounds;
    _blur.frame = b;
    _fx.frame = b;
    _tint.frame = b;
    _tintGrad.frame = _tint.bounds;
    _sheenClip.frame = b;
    _sheenView.frame = CGRectInset(_sheenClip.bounds, -30, -30);
    _sheen.frame = _sheenView.bounds;
    if ([self isShaped]) {
        // Forma exacta de la burbuja (con colita): sin redondeo propio
        for (UIView *v in @[_blur, _fx, _tint, _sheenClip]) [self applyShapeMaskTo:v];
        if (_lastRadius != 0) {
            _lastRadius = 0;
            self.layer.cornerRadius = 0;
            _fx.layer.cornerRadius = 0;
            self.clipsToBounds = NO;
        }
        [CATransaction commit];
        return;
    }
    if (_blur.maskView || _fx.maskView || _tint.maskView || _sheenClip.maskView) {
        for (UIView *v in @[_blur, _fx, _tint, _sheenClip]) v.maskView = nil;
        self.clipsToBounds = YES;
    }
    CGFloat r = [self currentRadius];
    if (r != _lastRadius) {
        _lastRadius = r;
        CACornerMask mask = self.capsule ? kAllCorners : self.cornerMask;
        for (CALayer *l in @[self.layer, _fx.layer]) {
            l.cornerRadius = r;
            l.maskedCorners = mask;
        }
        if (mask == kAllCorners) LGApplyCornerConfiguration(_fx, r, self.capsule);
    }
    [CATransaction commit];
}

- (void)traitCollectionDidChange:(UITraitCollection *)previous {
    [super traitCollectionDidChange:previous];
    [self refresh];
    [self setNeedsLayout];
}

@end

#pragma mark - LGCardBackgroundView

@implementation LGCardBackgroundView {
    LGGlassView *_glass;
    NSUInteger _ver;
}

- (instancetype)initWithFrame:(CGRect)frame {
    if ((self = [super initWithFrame:frame])) {
        self.backgroundColor = UIColor.clearColor;
        self.userInteractionEnabled = NO;
        _glass = [LGGlassView new];
        [self addSubview:_glass];
    }
    return self;
}

- (void)setCapsule:(BOOL)capsule {
    if (_capsule == capsule) return;
    _capsule = capsule;
    _glass.capsule = capsule;
    [self setNeedsLayout];
}

- (void)setHighlighted:(BOOL)highlighted {
    _highlighted = highlighted;
    _glass.highlighted = highlighted;
}

- (void)setGlow:(BOOL)glow {
    if (_glow == glow) return;
    _glow = glow;
    _glass.borderColorOverride = glow ? LGAccentColor() : nil;
    [self setNeedsLayout];
}

- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat sp = LGF(LGK_SPACING);
    CGRect r = self.capsule ? self.bounds : CGRectInset(self.bounds, 8 + sp, sp / 2.0);
    _glass.frame = r;
    [_glass setNeedsLayout];

    // Sombra suave fuera del vidrio
    BOOL shadow = (LGB(LGK_SHADOW) || self.glow) && !self.capsule && !self.highlighted;
    self.layer.shadowOpacity = shadow ? (self.glow ? 0.45 : 0.12) : 0;
    if (self.glow) _glass.borderColorOverride = LGAccentColor();   // sigue al tema
    if (shadow) {
        CGFloat rad = MIN(LGF(LGK_RADIUS), r.size.height / 2);
        self.layer.shadowColor = (self.glow ? LGAccentColor() : UIColor.blackColor).CGColor;
        self.layer.shadowRadius = self.glow ? 12 : 10;
        self.layer.shadowOffset = CGSizeMake(0, 4);
        self.layer.shadowPath = [UIBezierPath bezierPathWithRoundedRect:r cornerRadius:rad].CGPath;
    }
}

@end

#pragma mark - LGBackdropView

@implementation LGBackdropView {
    CAGradientLayer *_base, *_blob1, *_blob2;
    NSUInteger _ver;
}

- (CAGradientLayer *)makeBlob {
    CAGradientLayer *l = [CAGradientLayer layer];
    l.type = kCAGradientLayerRadial;
    l.startPoint = CGPointMake(0.5, 0.5);
    l.endPoint = CGPointMake(1, 1);
    return l;
}

- (instancetype)initWithFrame:(CGRect)frame {
    if ((self = [super initWithFrame:frame])) {
        self.userInteractionEnabled = NO;
        self.clipsToBounds = YES;
        _base = [CAGradientLayer layer];
        _base.startPoint = CGPointMake(0.5, 0);
        _base.endPoint = CGPointMake(0.5, 1);
        _blob1 = [self makeBlob];
        _blob2 = [self makeBlob];
        [self.layer addSublayer:_base];
        [self.layer addSublayer:_blob1];
        [self.layer addSublayer:_blob2];
        [self refresh];
    }
    return self;
}

- (void)refresh {
    _ver = LGPrefs.version;
    BOOL dark = self.traitCollection.userInterfaceStyle == UIUserInterfaceStyleDark;
    NSArray<UIColor *> *c = LGThemeColors(LGPrefs.theme, dark);
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    _base.colors = @[(id)c[0].CGColor, (id)c[1].CGColor];
    CGFloat a = dark ? 0.35 : 0.55;
    _blob1.colors = @[(id)[c[2] colorWithAlphaComponent:a].CGColor, (id)[c[2] colorWithAlphaComponent:0].CGColor];
    _blob2.colors = @[(id)[c[3] colorWithAlphaComponent:a * 0.9].CGColor, (id)[c[3] colorWithAlphaComponent:0].CGColor];
    [CATransaction commit];
    [_blob1 removeAnimationForKey:@"aurora"];
    [_blob2 removeAnimationForKey:@"aurora"];
    [self updateAnimation];
    [self updateAurora];
}

static UIColor *LGShiftHue(UIColor *c, CGFloat delta) {
    CGFloat h, s, b, a;
    if (![c getHue:&h saturation:&s brightness:&b alpha:&a]) return c;
    h = fmod(h + delta + 1.0, 1.0);
    return [UIColor colorWithHue:h saturation:MAX(s, 0.35) brightness:b alpha:a];
}

// Aurora: las manchas de color cambian de tono lentamente
- (void)updateAurora {
    BOOL on = LGB(LGK_AURORA) && self.window != nil;
    if (!on) {
        [_blob1 removeAnimationForKey:@"aurora"];
        [_blob2 removeAnimationForKey:@"aurora"];
        return;
    }
    if ([_blob1 animationForKey:@"aurora"]) return;
    BOOL dark = self.traitCollection.userInterfaceStyle == UIUserInterfaceStyleDark;
    NSArray<UIColor *> *c = LGThemeColors(LGPrefs.theme, dark);
    CGFloat a = dark ? 0.35 : 0.55;
    NSArray *blobs = @[_blob1, _blob2];
    for (NSUInteger i = 0; i < 2; i++) {
        UIColor *base = c[2 + i];
        NSMutableArray *values = [NSMutableArray array];
        for (NSNumber *d in @[@0, @0.12, @0.28, @0.45, @0.62, @0.80, @1.0]) {
            UIColor *col = LGShiftHue(base, d.doubleValue);
            [values addObject:@[(id)[col colorWithAlphaComponent:a].CGColor, (id)[col colorWithAlphaComponent:0].CGColor]];
        }
        CAKeyframeAnimation *k = [CAKeyframeAnimation animationWithKeyPath:@"colors"];
        k.values = values;
        k.duration = i == 0 ? 24 : 31;
        k.repeatCount = HUGE_VALF;
        k.removedOnCompletion = NO;
        k.calculationMode = kCAAnimationLinear;
        [blobs[i] addAnimation:k forKey:@"aurora"];
    }
}

- (void)updateAnimation {
    BOOL anim = LGB(LGK_ANIMATED) && self.window != nil;
    if (!anim) {
        [_blob1 removeAnimationForKey:@"lg"];
        [_blob2 removeAnimationForKey:@"lg"];
        return;
    }
    if ([_blob1 animationForKey:@"lg"]) return;
    CGFloat w = MAX(self.bounds.size.width, 300), h = MAX(self.bounds.size.height, 500);
    NSArray *moves = @[[NSValue valueWithCATransform3D:CATransform3DScale(CATransform3DMakeTranslation(w * 0.30, h * 0.15, 0), 1.15, 1.15, 1)],
                       [NSValue valueWithCATransform3D:CATransform3DScale(CATransform3DMakeTranslation(-w * 0.30, -h * 0.20, 0), 0.9, 0.9, 1)]];
    NSArray *blobs = @[_blob1, _blob2];
    for (NSUInteger i = 0; i < 2; i++) {
        CABasicAnimation *a = [CABasicAnimation animationWithKeyPath:@"transform"];
        a.fromValue = [NSValue valueWithCATransform3D:CATransform3DIdentity];
        a.toValue = moves[i];
        a.duration = i == 0 ? 9 : 12;
        a.autoreverses = YES;
        a.repeatCount = HUGE_VALF;
        a.removedOnCompletion = NO;
        a.timingFunction = [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseInEaseOut];
        [blobs[i] addAnimation:a forKey:@"lg"];
    }
}

- (void)didMoveToWindow {
    [super didMoveToWindow];
    [self updateAnimation];
    [self updateAurora];
}

- (void)layoutSubviews {
    [super layoutSubviews];
    if (_ver != LGPrefs.version) [self refresh];
    CGFloat w = self.bounds.size.width, h = self.bounds.size.height;
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    _base.frame = self.bounds;
    _blob1.frame = CGRectMake(-0.30 * w, 0.02 * h, 1.0 * w, 1.0 * w);
    _blob2.frame = CGRectMake(0.30 * w, 0.45 * h, 1.1 * w, 1.1 * w);
    // Si la lista está invertida (chat), enderezar el degradado
    CGAffineTransform t = self.superview.transform;
    self.layer.sublayerTransform = CATransform3DMakeScale(t.a < 0 ? -1 : 1, t.d < 0 ? -1 : 1, 1);
    [CATransaction commit];
}

- (void)traitCollectionDidChange:(UITraitCollection *)previous {
    [super traitCollectionDidChange:previous];
    [self refresh];
}

@end
