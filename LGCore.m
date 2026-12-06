// LiquidWA — núcleo
// Por AZA

#import "LGCore.h"
#import <objc/runtime.h>
#import <objc/message.h>

NSString *const LGPrefsChangedNotification = @"LGWAPrefsChangedNotification";

#pragma mark - Ajustes

static NSUInteger sVersion = 1;
static BOOL sEnabled, sNative, sClear, sBorders, sCards, sChips, sGradient, sGrouped, sBars, sTab, sSearch;
static CGFloat sTransp, sRadius, sSpacing;
static NSInteger sTheme;
static NSArray<NSString *> *sExcluded;

@implementation LGPrefs

+ (NSDictionary *)defaults {
    return @{
        LGK_ENABLED:  @YES,
        LGK_NATIVE:   @YES,
        LGK_CLEAR:    @NO,
        LGK_BORDERS:  @YES,
        LGK_CARDS:    @YES,
        LGK_CHIPS:    @YES,
        LGK_GRADIENT: @YES,
        LGK_GROUPED:  @YES,
        LGK_BARS:     @YES,
        LGK_TAB:      @YES,
        LGK_SEARCH:   @YES,
        LGK_TRANSP:   @0.55,
        LGK_RADIUS:   @22,
        LGK_SPACING:  @8,
        LGK_THEME:    @0,
        LGK_EXCLUDE:  @"",
    };
}

+ (void)reload {
    NSUserDefaults *d = NSUserDefaults.standardUserDefaults;
    [d registerDefaults:[self defaults]];
    sEnabled  = [d boolForKey:LGK_ENABLED];
    sNative   = [d boolForKey:LGK_NATIVE];
    sClear    = [d boolForKey:LGK_CLEAR];
    sBorders  = [d boolForKey:LGK_BORDERS];
    sCards    = [d boolForKey:LGK_CARDS];
    sChips    = [d boolForKey:LGK_CHIPS];
    sGradient = [d boolForKey:LGK_GRADIENT];
    sGrouped  = [d boolForKey:LGK_GROUPED];
    sBars     = [d boolForKey:LGK_BARS];
    sTab      = [d boolForKey:LGK_TAB];
    sSearch   = [d boolForKey:LGK_SEARCH];
    sTransp   = MIN(MAX([d doubleForKey:LGK_TRANSP], 0), 1);
    sRadius   = MIN(MAX([d doubleForKey:LGK_RADIUS], 0), 44);
    sSpacing  = MIN(MAX([d doubleForKey:LGK_SPACING], 0), 24);
    sTheme    = [d integerForKey:LGK_THEME];
    if (sTheme < 0 || sTheme >= (NSInteger)LGThemeNames().count) sTheme = 0;

    NSMutableArray *words = [NSMutableArray array];
    for (NSString *p in [([d stringForKey:LGK_EXCLUDE] ?: @"") componentsSeparatedByString:@","]) {
        NSString *t = [p stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
        if (t.length) [words addObject:t];
    }
    sExcluded = words;
    sVersion++;
}

+ (NSUInteger)version { return sVersion; }
+ (BOOL)enabled { return sEnabled; }
+ (BOOL)nativeGlass { return sNative; }
+ (BOOL)clearGlass { return sClear; }
+ (BOOL)borders { return sBorders; }
+ (BOOL)cards { return sCards; }
+ (BOOL)chips { return sChips; }
+ (BOOL)gradient { return sGradient; }
+ (BOOL)groupedGlass { return sGrouped; }
+ (BOOL)bars { return sBars; }
+ (BOOL)tabCapsule { return sTab; }
+ (BOOL)search { return sSearch; }
+ (CGFloat)transparency { return sTransp; }
+ (CGFloat)radius { return sRadius; }
+ (CGFloat)spacing { return sSpacing; }
+ (NSInteger)theme { return sTheme; }
+ (NSArray<NSString *> *)excludedKeywords { return sExcluded ?: @[]; }

+ (id)objectForKey:(NSString *)key {
    return [NSUserDefaults.standardUserDefaults objectForKey:key];
}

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

@end

#pragma mark - Temas

static UIColor *LGHex(uint32_t h, CGFloat a) {
    return [UIColor colorWithRed:((h >> 16) & 0xFF) / 255.0
                           green:((h >> 8) & 0xFF) / 255.0
                            blue:(h & 0xFF) / 255.0
                           alpha:a];
}

static const uint32_t kTop[]        = {0xD4EEDC, 0xD9E8F8, 0xE9DDF7, 0xF2F2F7, 0xFCE1CC};
static const uint32_t kBottom[]     = {0x86C49E, 0x8DB6E4, 0xB59CDB, 0xC9C9CF, 0xE8A0AE};
static const uint32_t kTopDark[]    = {0x12352A, 0x0D1D33, 0x221236, 0x1C1C1E, 0x33170F};
static const uint32_t kBottomDark[] = {0x03110A, 0x030A16, 0x0B0516, 0x000000, 0x140608};
static const uint32_t kAccent[]     = {0x34C759, 0x0A84FF, 0xAF52DE, 0x8E8E93, 0xFF9F0A};
static const uint32_t kAccent2[]    = {0x30D5C8, 0x64D2FF, 0xFF6FD8, 0xD1D1D6, 0xFF375F};

NSArray<NSString *> *LGThemeNames(void) {
    return @[@"Verde WhatsApp", @"Azul océano", @"Morado", @"Neutro", @"Atardecer"];
}

UIColor *LGAccentColor(void) { return LGHex(kAccent[LGPrefs.theme], 1); }

#pragma mark - Efectos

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

UIVisualEffect *LGMakeEffect(void) {
    if (LGPrefs.nativeGlass && LGNativeGlassAvailable()) {
        // iOS 26: Liquid Glass real de Apple
        Class g = NSClassFromString(@"UIGlassEffect");
        NSInteger style = LGPrefs.clearGlass ? 1 : 0; // 0 = regular · 1 = clear
        id effect = ((id (*)(id, SEL, NSInteger))objc_msgSend)(g, NSSelectorFromString(@"effectWithStyle:"), style);
        if ([effect respondsToSelector:NSSelectorFromString(@"setTintColor:")]) {
            UIColor *tint = [LGAccentColor() colorWithAlphaComponent:0.10 + (1 - LGPrefs.transparency) * 0.12];
            ((void (*)(id, SEL, id))objc_msgSend)(effect, NSSelectorFromString(@"setTintColor:"), tint);
        }
        if (effect) return effect;
    }
    // iOS 15–18: materiales de desenfoque del sistema
    CGFloat t = LGPrefs.transparency;
    UIBlurEffectStyle s = t > 0.66 ? UIBlurEffectStyleSystemUltraThinMaterial
                        : t > 0.33 ? UIBlurEffectStyleSystemThinMaterial
                                   : UIBlurEffectStyleSystemMaterial;
    return [UIBlurEffect effectWithStyle:s];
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

UIColor *LGGroupedCellColor(void) {
    static UIColor *cached; static NSUInteger ver;
    if (!cached || ver != LGPrefs.version) {
        ver = LGPrefs.version;
        CGFloat a = 0.30 + (1 - LGPrefs.transparency) * 0.50;
        cached = [UIColor colorWithDynamicProvider:^UIColor *(UITraitCollection *tc) {
            return tc.userInterfaceStyle == UIUserInterfaceStyleDark
                ? [UIColor colorWithWhite:0.12 alpha:a]
                : [UIColor colorWithWhite:1.0 alpha:a];
        }];
    }
    return cached;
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
        builtin = @[@"Bubble", @"Keyboard", @"Emoji", @"Sticker", @"Camera", @"Composer", @"Alert"];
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

@implementation LGGlassView {
    UIVisualEffectView *_fx;
    UIView *_tint;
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
        _lastRadius = -1;

        _fx = [[UIVisualEffectView alloc] initWithEffect:nil];
        _fx.clipsToBounds = YES;
        _fx.layer.cornerCurve = kCACornerCurveContinuous;
        [self addSubview:_fx];

        _tint = [UIView new];
        [self addSubview:_tint];

        _sheen = [CAGradientLayer layer];
        _sheen.startPoint = CGPointMake(0, 0);
        _sheen.endPoint = CGPointMake(1, 1);
        _sheen.locations = @[@0, @0.5, @1];
        [self.layer addSublayer:_sheen];

        [self refresh];
    }
    return self;
}

- (void)setCapsule:(BOOL)capsule {
    if (_capsule == capsule) return;
    _capsule = capsule;
    [self setNeedsLayout];
}

- (void)setHighlighted:(BOOL)highlighted {
    if (_highlighted == highlighted) return;
    _highlighted = highlighted;
    [self refresh];
}

- (CGFloat)currentRadius {
    CGFloat h = self.bounds.size.height;
    if (self.capsule) return h / 2;
    CGFloat r = self.fixedRadius > 0 ? self.fixedRadius : LGPrefs.radius;
    return MIN(r, h / 2);
}

- (void)refresh {
    _ver = LGPrefs.version;
    BOOL dark = self.traitCollection.userInterfaceStyle == UIUserInterfaceStyleDark;
    BOOL native = LGPrefs.nativeGlass && LGNativeGlassAvailable();
    CGFloat t = LGPrefs.transparency;

    _fx.effect = LGMakeEffect();

    CGFloat base = native ? 0.30 : 0.55;
    CGFloat a = (1.0 - t) * base + (self.highlighted ? 0.18 : 0);
    _tint.backgroundColor = dark ? [UIColor colorWithWhite:0.06 alpha:a] : [UIColor colorWithWhite:1 alpha:a];

    _sheen.colors = @[(id)[UIColor colorWithWhite:1 alpha:dark ? 0.10 : 0.32].CGColor,
                      (id)[UIColor colorWithWhite:1 alpha:0].CGColor,
                      (id)[UIColor colorWithWhite:1 alpha:dark ? 0.04 : 0.12].CGColor];
    _sheen.hidden = !LGPrefs.borders;

    self.layer.borderWidth = LGPrefs.borders ? 0.75 : 0;
    self.layer.borderColor = [UIColor colorWithWhite:1 alpha:dark ? 0.16 : 0.55].CGColor;
    _lastRadius = -1;
}

- (void)layoutSubviews {
    [super layoutSubviews];
    if (_ver != LGPrefs.version) [self refresh];

    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    _fx.frame = self.bounds;
    _tint.frame = self.bounds;
    _sheen.frame = self.bounds;
    CGFloat r = [self currentRadius];
    if (r != _lastRadius) {
        _lastRadius = r;
        self.layer.cornerRadius = r;
        _fx.layer.cornerRadius = r;
        LGApplyCornerConfiguration(_fx, r, self.capsule);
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

- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat sp = LGPrefs.spacing;
    _glass.frame = self.capsule ? self.bounds : CGRectInset(self.bounds, 8 + sp, sp / 2.0);
    [_glass setNeedsLayout];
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
    NSInteger t = LGPrefs.theme;
    BOOL dark = self.traitCollection.userInterfaceStyle == UIUserInterfaceStyleDark;
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    _base.colors = @[(id)LGHex(dark ? kTopDark[t] : kTop[t], 1).CGColor,
                     (id)LGHex(dark ? kBottomDark[t] : kBottom[t], 1).CGColor];
    CGFloat a = dark ? 0.35 : 0.55;
    _blob1.colors = @[(id)LGHex(kAccent[t], a).CGColor, (id)LGHex(kAccent[t], 0).CGColor];
    _blob2.colors = @[(id)LGHex(kAccent2[t], a * 0.9).CGColor, (id)LGHex(kAccent2[t], 0).CGColor];
    [CATransaction commit];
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
    [CATransaction commit];
}

- (void)traitCollectionDidChange:(UITraitCollection *)previous {
    [super traitCollectionDidChange:previous];
    [self refresh];
}

@end
