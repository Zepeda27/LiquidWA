// LiquidWA 2.0 — núcleo: ajustes, colores, vistas de vidrio y utilidades
// Por AZA

#import <UIKit/UIKit.h>

// ---- Claves de ajustes ----
#define LGK_ENABLED        @"LGWA_enabled"
#define LGK_NATIVE         @"LGWA_nativeGlass"
#define LGK_CLEAR          @"LGWA_clearGlass"
#define LGK_BORDERS        @"LGWA_borders"
#define LGK_SHADOW         @"LGWA_shadow"
#define LGK_OPACITY        @"LGWA_opacity"        // 0–1: cuánto color/blanco lleva el vidrio
#define LGK_BLUR           @"LGWA_blur"           // 0–1: desenfoque extra
#define LGK_TINT           @"LGWA_glassTint"      // hex o "" (sin color)
#define LGK_RADIUS         @"LGWA_radius"
#define LGK_SPACING        @"LGWA_spacing"
#define LGK_THEME          @"LGWA_theme"          // 0–4 predefinidos · 5 personalizado
#define LGK_BG_TOP         @"LGWA_bgTop"
#define LGK_BG_BOTTOM      @"LGWA_bgBottom"
#define LGK_ANIMATED       @"LGWA_animatedBg"
#define LGK_GRADIENT       @"LGWA_gradient"
#define LGK_CARDS          @"LGWA_cards"
#define LGK_CHIPS          @"LGWA_chips"
#define LGK_GROUPED        @"LGWA_groupedGlass"
#define LGK_BARS           @"LGWA_bars"
#define LGK_TAB            @"LGWA_tabCapsule"
#define LGK_SEARCH         @"LGWA_search"
#define LGK_CHAT_BUBBLES   @"LGWA_chatBubbles"
#define LGK_CHAT_COMPOSER  @"LGWA_chatComposer"
#define LGK_CHAT_BG        @"LGWA_chatThemeBg"     // fondo del tema dentro del chat
#define LGK_BUBBLE_SCALE   @"LGWA_bubbleScale"    // 0.8–1.2
#define LGK_BUBBLE_RADIUS  @"LGWA_bubbleRadius"
#define LGK_BUBBLE_KEEP    @"LGWA_bubbleKeep"     // 0–1: cuánto se ve el color original de WhatsApp
#define LGK_REPLACE_BUBBLES @"LGWA_replaceBubbles" // reemplazar fondo y colita de WhatsApp por los de LiquidWA
#define LGK_BUBBLE_TAIL    @"LGWA_bubbleTail"     // dibujar colita propia
#define LGK_BUBBLE_GRADIENT @"LGWA_bubbleGradient" // degradado del tema en mis burbujas
#define LGK_MOTION_SHEEN   @"LGWA_motionSheen"    // brillo que se mueve al inclinar el iPhone
#define LGK_AURORA         @"LGWA_aurora"         // colores del fondo que cambian lentamente
#define LGK_AUTO_THEME     @"LGWA_autoTheme"      // tema según la hora del día
#define LGK_UNREAD_GLOW    @"LGWA_unreadGlow"     // resaltar chats con mensajes sin leer
#define LGK_FLOAT_AUTOHIDE @"LGWA_floatAutoHide"  // el botón flotante se aparta al hacer scroll
#define LGK_MY_BUBBLE      @"LGWA_myBubbleColor"   // hex, "" o "theme"
#define LGK_OTHER_BUBBLE   @"LGWA_otherBubbleColor"
#define LGK_FLOAT_BUTTON   @"LGWA_floatingButton"
#define LGK_FLOAT_POS      @"LGWA_floatingPos"
#define LGK_SHAKE          @"LGWA_shake"
#define LGK_EXCLUDE        @"LGWA_exclude"
#define LGK_WELCOME        @"LGWA_welcome2"

#define LGB(k) [LGPrefs boolFor:(k)]
#define LGF(k) [LGPrefs floatFor:(k)]
#define LGC(k) [LGPrefs colorFor:(k)]

FOUNDATION_EXPORT NSString *const LGPrefsChangedNotification;
FOUNDATION_EXPORT NSString *const LGSettingsVisibilityNotification;

@interface LGPrefs : NSObject
+ (void)reload;
+ (NSUInteger)version;
+ (NSDictionary *)defaults;
+ (BOOL)boolFor:(NSString *)key;
+ (CGFloat)floatFor:(NSString *)key;
+ (NSString *)stringFor:(NSString *)key;
+ (UIColor *)colorFor:(NSString *)key;      // nil si está vacío · "theme" = color del tema
+ (NSInteger)theme;
+ (NSArray<NSString *> *)excludedKeywords;
+ (void)savePref:(id)value forKey:(NSString *)key notify:(BOOL)notify;
+ (void)notifyChanged;
+ (void)resetAll;
+ (NSString *)exportTheme;
+ (BOOL)importTheme:(NSString *)code;
@end

// ---- Colores ----
FOUNDATION_EXPORT UIColor *LGColorFromHex(NSString *hex);
FOUNDATION_EXPORT NSString *LGHexFromColor(UIColor *color);
FOUNDATION_EXPORT NSArray<NSString *> *LGPaletteHexes(void);
FOUNDATION_EXPORT NSArray<NSString *> *LGThemeNames(void);
/// [arriba, abajo, mancha1, mancha2] para un tema y modo
FOUNDATION_EXPORT NSArray<UIColor *> *LGThemeColors(NSInteger theme, BOOL dark);
FOUNDATION_EXPORT UIColor *LGAccentColor(void);
/// Tema que corresponde a la hora actual (mañana, tarde, atardecer, noche)
FOUNDATION_EXPORT NSInteger LGAutoThemeIndex(void);
/// Burbuja redondeada con colita de LiquidWA (r = rectángulo de la burbuja dentro del vidrio)
FOUNDATION_EXPORT UIBezierPath *LGBubblePathWithTail(CGRect r, CGFloat radius, BOOL right);

// ---- Sistema ----
FOUNDATION_EXPORT BOOL LGNativeGlassAvailable(void);
FOUNDATION_EXPORT BOOL LGSystemIsAtLeast26(void);
FOUNDATION_EXPORT UIViewController *LGViewControllerForView(UIView *v);
FOUNDATION_EXPORT UIViewController *LGTopViewController(void);
FOUNDATION_EXPORT NSArray<UIWindow *> *LGAllWindows(void);
FOUNDATION_EXPORT BOOL LGIsExcluded(UIView *v);

/// Panel de vidrio: Liquid Glass nativo (iOS 26+) o desenfoque, sin color por defecto.
@interface LGGlassView : UIView
@property (nonatomic) BOOL capsule;              // bordes totalmente redondos
@property (nonatomic) CGFloat fixedRadius;       // > 0 ignora el ajuste global
@property (nonatomic) BOOL square;               // sin redondeo propio
@property (nonatomic) CACornerMask cornerMask;   // esquinas a redondear
@property (nonatomic) BOOL highlighted;          // pulsado/seleccionado
@property (nonatomic, strong) UIColor *tintOverride; // color propio (burbujas)
@property (nonatomic, strong) UIImage *maskImage;       // forma exacta (imagen de la burbuja, con colita)
@property (nonatomic) CGAffineTransform maskTransform;  // p. ej. imagen espejada
@property (nonatomic, strong) UIBezierPath *maskPath;   // forma exacta (trazado de la burbuja)
@property (nonatomic) BOOL gradientTint;                // degradado del tema en lugar de color plano
@property (nonatomic, strong) UIColor *borderColorOverride; // borde de color (chats no leídos)
- (void)refresh;
@end

/// Fondo de celda: tarjeta flotante (con márgenes y sombra) o cápsula.
@interface LGCardBackgroundView : UIView
@property (nonatomic) BOOL capsule;
@property (nonatomic) BOOL highlighted;
@property (nonatomic) BOOL glow;        // chat con mensajes sin leer
@end

/// Fondo degradado con manchas de color (opcionalmente animadas).
@interface LGBackdropView : UIView
- (void)refresh;
@end

/// Contenedor débil para objetos asociados.
@interface LGWeakBox : NSObject
@property (nonatomic, weak) id obj;
@end
