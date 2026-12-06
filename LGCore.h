// LiquidWA — núcleo: ajustes, vistas de cristal y utilidades
// Por AZA

#import <UIKit/UIKit.h>

#define LGK_ENABLED  @"LGWA_enabled"
#define LGK_NATIVE   @"LGWA_nativeGlass"
#define LGK_CLEAR    @"LGWA_clearGlass"
#define LGK_BORDERS  @"LGWA_borders"
#define LGK_CARDS    @"LGWA_cards"
#define LGK_CHIPS    @"LGWA_chips"
#define LGK_GRADIENT @"LGWA_gradient"
#define LGK_GROUPED  @"LGWA_groupedGlass"
#define LGK_BARS     @"LGWA_bars"
#define LGK_TAB      @"LGWA_tabCapsule"
#define LGK_SEARCH   @"LGWA_search"
#define LGK_TRANSP   @"LGWA_transparency"
#define LGK_RADIUS   @"LGWA_radius"
#define LGK_SPACING  @"LGWA_spacing"
#define LGK_THEME    @"LGWA_theme"
#define LGK_EXCLUDE  @"LGWA_exclude"
#define LGK_WELCOME  @"LGWA_welcomeShown"

FOUNDATION_EXPORT NSString *const LGPrefsChangedNotification;

@interface LGPrefs : NSObject
+ (void)reload;
+ (NSUInteger)version;
+ (BOOL)enabled;
+ (BOOL)nativeGlass;
+ (BOOL)clearGlass;
+ (BOOL)borders;
+ (BOOL)cards;
+ (BOOL)chips;
+ (BOOL)gradient;
+ (BOOL)groupedGlass;
+ (BOOL)bars;
+ (BOOL)tabCapsule;
+ (BOOL)search;
+ (CGFloat)transparency;   // 0 = más opaco · 1 = más transparente
+ (CGFloat)radius;         // redondeo de tarjetas (pt)
+ (CGFloat)spacing;        // separación entre tarjetas (pt)
+ (NSInteger)theme;
+ (NSArray<NSString *> *)excludedKeywords;
+ (id)objectForKey:(NSString *)key;
+ (void)savePref:(id)value forKey:(NSString *)key notify:(BOOL)notify;
+ (void)notifyChanged;
+ (void)resetAll;
@end

FOUNDATION_EXPORT NSArray<NSString *> *LGThemeNames(void);
FOUNDATION_EXPORT UIColor *LGAccentColor(void);
FOUNDATION_EXPORT BOOL LGNativeGlassAvailable(void);
FOUNDATION_EXPORT BOOL LGSystemIsAtLeast26(void);
FOUNDATION_EXPORT UIVisualEffect *LGMakeEffect(void);
FOUNDATION_EXPORT UIColor *LGGroupedCellColor(void);
FOUNDATION_EXPORT UIViewController *LGViewControllerForView(UIView *v);
FOUNDATION_EXPORT UIViewController *LGTopViewController(void);
FOUNDATION_EXPORT NSArray<UIWindow *> *LGAllWindows(void);
FOUNDATION_EXPORT BOOL LGIsExcluded(UIView *v);

/// Panel de cristal: desenfoque (o UIGlassEffect nativo en iOS 26) + tinte + brillo + borde.
@interface LGGlassView : UIView
@property (nonatomic) BOOL capsule;          // bordes totalmente redondos
@property (nonatomic) CGFloat fixedRadius;   // > 0 ignora el ajuste global
@property (nonatomic) BOOL highlighted;      // estado pulsado/seleccionado
- (void)refresh;
@end

/// Fondo de celda: tarjeta flotante de cristal (con márgenes) o cápsula.
@interface LGCardBackgroundView : UIView
@property (nonatomic) BOOL capsule;
@property (nonatomic) BOOL highlighted;
@end

/// Fondo degradado con manchas de color para que el cristal "refracte".
@interface LGBackdropView : UIView
- (void)refresh;
@end
