// LiquidWA — Liquid Glass para WhatsApp
// Por AZA
//
// Estrategia: en vez de depender de clases internas de WhatsApp (que cambian
// en cada versión), se modifican los componentes de UIKit que WhatsApp usa:
// listas, celdas, barras de navegación/pestañas y buscador.

#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import "LGCore.h"
#import "LGSettingsViewController.h"

#define LGRetain OBJC_ASSOCIATION_RETAIN_NONATOMIC

static char kLGListStyledKey, kLGOrigBgKey, kLGOrigSepKey, kLGInsetKey,
            kLGTabGlassKey, kLGGestureKey, kLGSearchGlassKey, kLGSearchBarKey, kLGBarVerKey;

#pragma mark - Utilidades de color

static BOOL LGColorIsOpaque(UIColor *c) {
    return c && CGColorGetAlpha(c.CGColor) > 0.9;
}

// Blancos / grises / negros (no toca colores de marca como el verde de "Todos")
static BOOL LGColorIsNeutral(UIColor *c) {
    CGFloat r, g, b, a;
    if (![c getRed:&r green:&g blue:&b alpha:&a]) {
        CGFloat w;
        return [c getWhite:&w alpha:&a];
    }
    return (MAX(r, MAX(g, b)) - MIN(r, MIN(g, b))) < 0.08;
}

static void LGClearIfNeutral(UIView *v) {
    UIColor *c = v.backgroundColor;
    if (LGColorIsOpaque(c) && LGColorIsNeutral(c)) v.backgroundColor = UIColor.clearColor;
}

#pragma mark - Listas (fondo degradado)

static BOOL LGIsVerticalList(UIScrollView *sv) {
    CGSize s = sv.bounds.size;
    if (s.width < 200 || s.height < 200) return NO;
    CGAffineTransform t = sv.transform;
    if (t.a < 0 || t.d < 0) return NO; // listas invertidas = conversación
    if ([sv isKindOfClass:UICollectionView.class]) {
        UICollectionViewLayout *l = ((UICollectionView *)sv).collectionViewLayout;
        if ([l isKindOfClass:UICollectionViewFlowLayout.class] &&
            ((UICollectionViewFlowLayout *)l).scrollDirection == UICollectionViewScrollDirectionHorizontal) return NO;
    }
    return YES;
}

static BOOL LGListIsStyled(UIScrollView *sv) {
    return objc_getAssociatedObject(sv, &kLGListStyledKey) != nil;
}

static void LGStyleSeparators(UITableView *tv) {
    BOOL hide = LGPrefs.enabled && LGPrefs.cards && tv.style == UITableViewStylePlain;
    NSNumber *orig = objc_getAssociatedObject(tv, &kLGOrigSepKey);
    if (hide && !orig) {
        if (!LGIsVerticalList(tv) || LGIsExcluded(tv)) return;
        if (!LGListIsStyled(tv) && !LGColorIsOpaque(tv.backgroundColor)) return;
        objc_setAssociatedObject(tv, &kLGOrigSepKey, @(tv.separatorStyle), LGRetain);
        tv.separatorStyle = UITableViewCellSeparatorStyleNone;
    } else if (!hide && orig) {
        objc_setAssociatedObject(tv, &kLGOrigSepKey, nil, LGRetain);
        tv.separatorStyle = (UITableViewCellSeparatorStyle)orig.integerValue;
    }
}

static void LGStyleList(UIScrollView *sv) {
    BOOL on = LGPrefs.enabled && LGPrefs.gradient;
    BOOL styled = LGListIsStyled(sv);

    if (!on && styled) {
        objc_setAssociatedObject(sv, &kLGListStyledKey, nil, LGRetain);
        if ([[(id)sv backgroundView] isKindOfClass:LGBackdropView.class]) [(id)sv setBackgroundView:nil];
        sv.backgroundColor = objc_getAssociatedObject(sv, &kLGOrigBgKey);
    } else if (on && !styled && sv.window &&
               LGColorIsOpaque(sv.backgroundColor) &&      // las transparentes (chat sobre fondo) se respetan
               [(id)sv backgroundView] == nil &&            // la app no usa ya su propio fondo
               LGIsVerticalList(sv) && !LGIsExcluded(sv)) {
        objc_setAssociatedObject(sv, &kLGOrigBgKey, sv.backgroundColor, LGRetain);
        objc_setAssociatedObject(sv, &kLGListStyledKey, @YES, LGRetain);
        sv.backgroundColor = UIColor.clearColor;
        [(id)sv setBackgroundView:[[LGBackdropView alloc] initWithFrame:sv.bounds]];
    }

    if ([sv isKindOfClass:UITableView.class]) LGStyleSeparators((UITableView *)sv);
}

static UIColor *LGFilterListBackground(UIScrollView *sv, UIColor *c) {
    if (LGListIsStyled(sv) && c && CGColorGetAlpha(c.CGColor) > 0.01) {
        objc_setAssociatedObject(sv, &kLGOrigBgKey, c, LGRetain);
        return UIColor.clearColor;
    }
    return c;
}

#pragma mark - Celdas (tarjetas y cápsulas)

typedef NS_ENUM(NSInteger, LGCellKind) { LGCellNone, LGCellCard, LGCellChip, LGCellGrouped };

static UIScrollView *LGListForCell(UIView *cell) {
    UIView *v = cell.superview;
    for (int i = 0; v && i < 4; i++, v = v.superview) {
        if ([v isKindOfClass:UITableView.class] || [v isKindOfClass:UICollectionView.class]) return (UIScrollView *)v;
    }
    return nil;
}

static LGCellKind LGKindForCell(UIView *cell, UIScrollView *list) {
    if (!list || LGIsExcluded(list) || LGIsExcluded(cell)) return LGCellNone;
    CGSize cs = cell.bounds.size, ls = list.bounds.size;
    BOOL opaqueList = LGListIsStyled(list) || LGColorIsOpaque(list.backgroundColor);

    if ([list isKindOfClass:UITableView.class]) {
        if (((UITableView *)list).style != UITableViewStylePlain)
            return (LGListIsStyled(list) && LGPrefs.groupedGlass) ? LGCellGrouped : LGCellNone;
        if (LGPrefs.cards && opaqueList && LGIsVerticalList(list) &&
            cs.height >= 40 && cs.height <= 160 && cs.width >= ls.width * 0.85) return LGCellCard;
        return LGCellNone;
    }

    // UICollectionView: filtros horizontales tipo "Todos · No leídos · Grupos"
    if (LGPrefs.chips && ls.height <= 90 && cs.height >= 22 && cs.height <= 52 &&
        cs.width <= 240 && ls.width > cs.width * 1.5) return LGCellChip;

    if (LGPrefs.cards && opaqueList && LGIsVerticalList(list) &&
        cs.height >= 44 && cs.height <= 160 && cs.width >= ls.width * 0.85) return LGCellCard;
    return LGCellNone;
}

static void LGStyleGroupedCell(UIView *cellView) {
    id cell = cellView;
    UIColor *glass = LGGroupedCellColor();
    if ([cell respondsToSelector:@selector(backgroundConfiguration)] && [cell backgroundConfiguration]) {
        UIBackgroundConfiguration *bc = [cell backgroundConfiguration];
        if (bc.backgroundColor != glass) {
            bc = [bc copy];
            bc.backgroundColor = glass;
            [cell setBackgroundConfiguration:bc];
        }
    } else if (cellView.backgroundColor != glass) {
        cellView.backgroundColor = glass;
    }
}

static void LGStyleCell(UIView *cellView) {
    id cell = cellView;
    BOOL ours = [[cell backgroundView] isKindOfClass:LGCardBackgroundView.class];
    LGCellKind kind = LGPrefs.enabled ? LGKindForCell(cellView, LGListForCell(cellView)) : LGCellNone;

    if (kind == LGCellNone || kind == LGCellGrouped) {
        if (ours) {
            [cell setBackgroundView:nil];
            if ([[cell selectedBackgroundView] isKindOfClass:LGCardBackgroundView.class]) [cell setSelectedBackgroundView:nil];
            objc_setAssociatedObject(cell, &kLGInsetKey, nil, LGRetain);
        }
        if (kind == LGCellGrouped) LGStyleGroupedCell(cellView);
        return;
    }

    BOOL chip = (kind == LGCellChip);
    if (!ours) {
        if ([cell respondsToSelector:@selector(setAutomaticallyUpdatesBackgroundConfiguration:)]) {
            [cell setAutomaticallyUpdatesBackgroundConfiguration:NO];
            [cell setBackgroundConfiguration:nil];
        }
        LGCardBackgroundView *bg = [LGCardBackgroundView new];
        LGCardBackgroundView *sel = [LGCardBackgroundView new];
        sel.highlighted = YES;
        [cell setBackgroundView:bg];
        [cell setSelectedBackgroundView:sel];
    }
    ((LGCardBackgroundView *)[cell backgroundView]).capsule = chip;
    id sel = [cell selectedBackgroundView];
    if ([sel isKindOfClass:LGCardBackgroundView.class]) ((LGCardBackgroundView *)sel).capsule = chip;

    // Quitar fondos blancos/grises para que se vea el cristal
    LGClearIfNeutral(cellView);
    UIView *content = [cell contentView];
    LGClearIfNeutral(content);
    for (UIView *s in content.subviews) {
        if (s.bounds.size.width >= content.bounds.size.width - 1 &&
            s.bounds.size.height >= content.bounds.size.height - 1) LGClearIfNeutral(s);
    }

    // Margen interior para que el avatar no toque el borde de la tarjeta
    if (!chip) {
        CGRect f = content.frame;
        NSValue *last = objc_getAssociatedObject(cell, &kLGInsetKey);
        if (!last || !CGRectEqualToRect(last.CGRectValue, f)) {
            CGFloat pad = 8 + LGPrefs.spacing / 2.0;
            f = CGRectInset(f, pad, 0);
            content.frame = f;
            objc_setAssociatedObject(cell, &kLGInsetKey, [NSValue valueWithCGRect:f], LGRetain);
        }
    }
}

#pragma mark - Barras de cristal

static UIBarAppearance *LGGlassAppearance(UIBarAppearance *ap, BOOL edge) {
    if (!ap || !LGPrefs.enabled || !LGPrefs.bars) return ap;
    UIBarAppearance *c = [ap copy];
    [c configureWithTransparentBackground];
    if (!edge) c.backgroundEffect = [UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemUltraThinMaterial];
    c.backgroundColor = edge ? UIColor.clearColor : [LGAccentColor() colorWithAlphaComponent:0.05];
    c.shadowColor = UIColor.clearColor;
    return c;
}

static BOOL LGTabCapsuleActive(void) {
    // En iOS 26 la barra de pestañas ya es una cápsula de cristal nativa
    return LGPrefs.enabled && LGPrefs.tabCapsule && !LGSystemIsAtLeast26();
}

static UITabBarAppearance *LGTabAppearance(UITabBarAppearance *ap, BOOL edge) {
    if (!ap || LGSystemIsAtLeast26()) return ap;
    if (LGTabCapsuleActive()) {
        UITabBarAppearance *c = [ap copy];
        [c configureWithTransparentBackground];
        c.shadowColor = UIColor.clearColor;
        return c;
    }
    return (UITabBarAppearance *)LGGlassAppearance(ap, edge);
}

static void LGStyleNavBar(UINavigationBar *bar) {
    if (!LGPrefs.enabled || !LGPrefs.bars) return;
    NSNumber *v = objc_getAssociatedObject(bar, &kLGBarVerKey);
    if (v.unsignedIntegerValue == LGPrefs.version) return;
    objc_setAssociatedObject(bar, &kLGBarVerKey, @(LGPrefs.version), LGRetain);
    UINavigationBarAppearance *std = bar.standardAppearance;
    bar.standardAppearance = std;                               // pasa por el hook
    bar.scrollEdgeAppearance = bar.scrollEdgeAppearance ?: std; // arriba: totalmente transparente
}

static void LGStyleTabBar(UITabBar *bar) {
    LGGlassView *g = objc_getAssociatedObject(bar, &kLGTabGlassKey);
    if (!LGTabCapsuleActive()) {
        if (g) { [g removeFromSuperview]; objc_setAssociatedObject(bar, &kLGTabGlassKey, nil, LGRetain); }
        return;
    }
    if (!g) {
        g = [LGGlassView new];
        g.capsule = YES;
        objc_setAssociatedObject(bar, &kLGTabGlassKey, g, LGRetain);
        bar.standardAppearance = bar.standardAppearance;
        bar.scrollEdgeAppearance = bar.scrollEdgeAppearance ?: bar.standardAppearance;
    }
    if (g.superview != bar) [bar insertSubview:g atIndex:0];
    else [bar sendSubviewToBack:g];
    CGFloat w = bar.bounds.size.width;
    CGFloat h = MAX(bar.bounds.size.height - bar.safeAreaInsets.bottom, 44);
    g.frame = CGRectMake(12, 2, w - 24, h - 4);
}

#pragma mark - Buscador

static void LGStyleSearchField(UITextField *tf) {
    LGGlassView *g = objc_getAssociatedObject(tf, &kLGSearchGlassKey);
    BOOL want = LGPrefs.enabled && LGPrefs.search && !LGIsExcluded(tf);
    if (!want) {
        if (g) {
            [g removeFromSuperview];
            objc_setAssociatedObject(tf, &kLGSearchGlassKey, nil, LGRetain);
            for (UIView *s in tf.subviews)
                if ([NSStringFromClass(s.class) containsString:@"Background"]) s.alpha = 1;
        }
        return;
    }
    for (UIView *s in tf.subviews) {
        if (s != g && [NSStringFromClass(s.class) containsString:@"Background"]) s.alpha = 0;
    }
    if (!g) {
        g = [LGGlassView new];
        g.capsule = YES;
        objc_setAssociatedObject(tf, &kLGSearchGlassKey, g, LGRetain);
    }
    if (g.superview != tf) [tf insertSubview:g atIndex:0];
    else [tf sendSubviewToBack:g];
    g.frame = tf.bounds;
    tf.backgroundColor = UIColor.clearColor;
}

#pragma mark - Gesto para abrir ajustes

@interface LGGestureTarget : NSObject
+ (instancetype)shared;
@end

@implementation LGGestureTarget
+ (instancetype)shared {
    static LGGestureTarget *t; static dispatch_once_t once;
    dispatch_once(&once, ^{ t = [LGGestureTarget new]; });
    return t;
}
- (void)handle:(UILongPressGestureRecognizer *)g {
    if (g.state == UIGestureRecognizerStateBegan) [LGSettingsViewController presentFromTopViewController];
}
@end

static void LGShowWelcomeIfNeeded(void) {
    static BOOL scheduled;
    if (scheduled || [NSUserDefaults.standardUserDefaults boolForKey:LGK_WELCOME]) return;
    scheduled = YES;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(2.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        UIViewController *top = LGTopViewController();
        if (!top) return;
        [NSUserDefaults.standardUserDefaults setBool:YES forKey:LGK_WELCOME];
        UIAlertController *a = [UIAlertController
            alertControllerWithTitle:@"LiquidWA ✨"
                             message:@"Cristal líquido activado.\n\nMantén pulsada la pantalla con 3 dedos para abrir los ajustes (transparencia, redondeo, colores…).\n\nPor AZA"
                      preferredStyle:UIAlertControllerStyleAlert];
        [a addAction:[UIAlertAction actionWithTitle:@"Abrir ajustes" style:UIAlertActionStyleDefault handler:^(UIAlertAction *x) {
            [LGSettingsViewController presentFromTopViewController];
        }]];
        [a addAction:[UIAlertAction actionWithTitle:@"Entendido" style:UIAlertActionStyleCancel handler:nil]];
        [top presentViewController:a animated:YES completion:nil];
    });
}

static void LGInstallGesture(UIWindow *w) {
    if (objc_getAssociatedObject(w, &kLGGestureKey)) return;
    NSString *wn = NSStringFromClass(w.class);
    if ([wn containsString:@"Keyboard"] || [wn containsString:@"TextEffects"]) return;
    UILongPressGestureRecognizer *lp = [[UILongPressGestureRecognizer alloc]
        initWithTarget:LGGestureTarget.shared action:@selector(handle:)];
    lp.numberOfTouchesRequired = 3;
    lp.minimumPressDuration = 0.6;
    lp.cancelsTouchesInView = NO;
    lp.delaysTouchesBegan = NO;
    [w addGestureRecognizer:lp];
    objc_setAssociatedObject(w, &kLGGestureKey, lp, LGRetain);
    LGShowWelcomeIfNeeded();
}

#pragma mark - Refresco en vivo

static void LGRefreshView(UIView *v) {
    if ([v isKindOfClass:UINavigationBar.class]) LGStyleNavBar((UINavigationBar *)v);
    else if ([v isKindOfClass:UITabBar.class]) LGStyleTabBar((UITabBar *)v);
    else if ([v isKindOfClass:UITableView.class] || [v isKindOfClass:UICollectionView.class]) LGStyleList((UIScrollView *)v);
    else if ([v isKindOfClass:UITableViewCell.class] || [v isKindOfClass:UICollectionViewCell.class]) LGStyleCell(v);
    [v setNeedsLayout];
    for (UIView *s in v.subviews) LGRefreshView(s);
}

static void LGRefreshAll(void) {
    for (UIWindow *w in LGAllWindows()) {
        LGRefreshView(w);
        [w layoutIfNeeded];
    }
}

#pragma mark - Hooks

%hook UITableView
- (void)layoutSubviews {
    %orig;
    LGStyleList(self);
}
- (void)setBackgroundColor:(UIColor *)color {
    %orig(LGFilterListBackground(self, color));
}
- (void)setSeparatorStyle:(UITableViewCellSeparatorStyle)style {
    if (objc_getAssociatedObject(self, &kLGOrigSepKey) && style != UITableViewCellSeparatorStyleNone) {
        objc_setAssociatedObject(self, &kLGOrigSepKey, @(style), LGRetain);
        style = UITableViewCellSeparatorStyleNone;
    }
    %orig(style);
}
%end

%hook UICollectionView
- (void)layoutSubviews {
    %orig;
    LGStyleList(self);
}
- (void)setBackgroundColor:(UIColor *)color {
    %orig(LGFilterListBackground(self, color));
}
%end

%hook UITableViewCell
- (void)layoutSubviews {
    %orig;
    LGStyleCell(self);
}
%end

%hook UICollectionViewCell
- (void)layoutSubviews {
    %orig;
    LGStyleCell(self);
}
%end

%hook UINavigationBar
- (void)didMoveToWindow {
    %orig;
    if (self.window) LGStyleNavBar(self);
}
- (void)setStandardAppearance:(UINavigationBarAppearance *)ap {
    %orig((UINavigationBarAppearance *)LGGlassAppearance(ap, NO));
}
- (void)setScrollEdgeAppearance:(UINavigationBarAppearance *)ap {
    %orig((UINavigationBarAppearance *)LGGlassAppearance(ap, YES));
}
- (void)setCompactAppearance:(UINavigationBarAppearance *)ap {
    %orig((UINavigationBarAppearance *)LGGlassAppearance(ap, NO));
}
%end

%hook UINavigationItem
- (void)setStandardAppearance:(UINavigationBarAppearance *)ap {
    %orig((UINavigationBarAppearance *)LGGlassAppearance(ap, NO));
}
- (void)setScrollEdgeAppearance:(UINavigationBarAppearance *)ap {
    %orig((UINavigationBarAppearance *)LGGlassAppearance(ap, YES));
}
- (void)setCompactAppearance:(UINavigationBarAppearance *)ap {
    %orig((UINavigationBarAppearance *)LGGlassAppearance(ap, NO));
}
%end

%hook UITabBar
- (void)layoutSubviews {
    %orig;
    LGStyleTabBar(self);
}
- (void)setStandardAppearance:(UITabBarAppearance *)ap {
    %orig(LGTabAppearance(ap, NO));
}
- (void)setScrollEdgeAppearance:(UITabBarAppearance *)ap {
    %orig(LGTabAppearance(ap, YES));
}
%end

%hook UISearchBar
- (void)layoutSubviews {
    %orig;
    if (LGPrefs.enabled && LGPrefs.search && !objc_getAssociatedObject(self, &kLGSearchBarKey) && !LGIsExcluded(self)) {
        objc_setAssociatedObject(self, &kLGSearchBarKey, @YES, LGRetain);
        self.backgroundImage = [UIImage new];
    }
}
%end

%hook UISearchTextField
- (void)layoutSubviews {
    %orig;
    LGStyleSearchField(self);
}
%end

%hook UIWindow
- (void)makeKeyAndVisible {
    %orig;
    LGInstallGesture(self);
}
- (void)becomeKeyWindow {
    %orig;
    LGInstallGesture(self);
}
%end

%ctor {
    @autoreleasepool {
        // No cargar en extensiones (notificaciones, compartir, widgets…)
        if ([NSBundle.mainBundle.bundlePath hasSuffix:@".appex"]) return;
        [LGPrefs reload];
        %init;
        [NSNotificationCenter.defaultCenter addObserverForName:LGPrefsChangedNotification
                                                        object:nil
                                                         queue:NSOperationQueue.mainQueue
                                                    usingBlock:^(NSNotification *n) { LGRefreshAll(); }];
    }
}
