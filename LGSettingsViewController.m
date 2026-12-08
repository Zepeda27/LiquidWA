// LiquidWA 2.0 — panel de ajustes dentro de WhatsApp
// Por AZA

#import "LGSettingsViewController.h"
#import "LGCore.h"
#import <objc/runtime.h>

typedef NS_ENUM(NSInteger, LGRowType) {
    LGRowSwitch,
    LGRowSlider,
    LGRowPalette,
    LGRowThemes,
    LGRowColorWell,
    LGRowSegment,
    LGRowText,
    LGRowAction,
};

@interface LGRow : NSObject
@property (nonatomic) LGRowType type;
@property (nonatomic, copy) NSString *title;
@property (nonatomic, copy) NSString *key;
@property (nonatomic) CGFloat min, max;
@property (nonatomic) BOOL percent;
@property (nonatomic) BOOL allowsNone;
@property (nonatomic, copy) NSArray<NSString *> *options;
@property (nonatomic) SEL action;
@property (nonatomic) BOOL destructive;
@end
@implementation LGRow
@end

@interface LGSection : NSObject
@property (nonatomic, copy) NSString *title, *footer;
@property (nonatomic, copy) NSArray<LGRow *> *rows;
@end
@implementation LGSection
@end

static LGRow *LGSwitchRow(NSString *t, NSString *k) {
    LGRow *r = [LGRow new]; r.type = LGRowSwitch; r.title = t; r.key = k; return r;
}
static LGRow *LGSliderRow(NSString *t, NSString *k, CGFloat min, CGFloat max, BOOL percent) {
    LGRow *r = [LGRow new]; r.type = LGRowSlider; r.title = t; r.key = k; r.min = min; r.max = max; r.percent = percent; return r;
}
static LGRow *LGPaletteRow(NSString *t, NSString *k, BOOL none) {
    LGRow *r = [LGRow new]; r.type = LGRowPalette; r.title = t; r.key = k; r.allowsNone = none; return r;
}
static LGRow *LGColorWellRow(NSString *t, NSString *k) {
    LGRow *r = [LGRow new]; r.type = LGRowColorWell; r.title = t; r.key = k; return r;
}
static LGRow *LGActionRow(NSString *t, SEL a, BOOL destructive) {
    LGRow *r = [LGRow new]; r.type = LGRowAction; r.title = t; r.action = a; r.destructive = destructive; return r;
}
static LGSection *LGMakeSection(NSString *title, NSString *footer, NSArray *rows) {
    LGSection *s = [LGSection new]; s.title = title; s.footer = footer; s.rows = rows; return s;
}

static char kLGRowKey;

#pragma mark - Vista previa

@interface LGPreviewHeader : UIView
@property (nonatomic) BOOL compact;   // oculta título y filtros para dejar más espacio
@end

@implementation LGPreviewHeader {
    LGBackdropView *_backdrop;
    LGGlassView *_card, *_chip1, *_chip2, *_bubbleIn, *_bubbleOut;
    UILabel *_title, *_subtitle, *_name, *_message, *_chipLabel1, *_chipLabel2, *_inLabel, *_outLabel;
    UIView *_avatar;
    UIImageView *_toggleIcon;
}

- (UILabel *)label:(UIFont *)font color:(UIColor *)c {
    UILabel *l = [UILabel new];
    l.font = font;
    l.textColor = c;
    return l;
}

- (instancetype)initWithFrame:(CGRect)frame {
    if ((self = [super initWithFrame:frame])) {
        self.clipsToBounds = YES;
        self.layer.cornerRadius = 24;
        self.layer.cornerCurve = kCACornerCurveContinuous;
        _backdrop = [LGBackdropView new];
        [self addSubview:_backdrop];

        _chip1 = [LGGlassView new]; _chip1.capsule = YES; _chip1.highlighted = YES;
        _chip2 = [LGGlassView new]; _chip2.capsule = YES;
        _card = [LGGlassView new];
        _bubbleIn = [LGGlassView new];
        _bubbleOut = [LGGlassView new];
        for (UIView *v in @[_chip1, _chip2, _card, _bubbleIn, _bubbleOut]) [self addSubview:v];

        _title = [self label:[UIFont systemFontOfSize:26 weight:UIFontWeightBold] color:UIColor.labelColor];
        _title.text = @"LiquidWA";
        _subtitle = [self label:[UIFont systemFontOfSize:12 weight:UIFontWeightMedium] color:UIColor.secondaryLabelColor];
        _subtitle.text = @"Vidrio líquido para WhatsApp · por AZA";
        _chipLabel1 = [self label:[UIFont systemFontOfSize:13 weight:UIFontWeightSemibold] color:UIColor.labelColor];
        _chipLabel1.text = @"Todos";
        _chipLabel2 = [self label:[UIFont systemFontOfSize:13 weight:UIFontWeightMedium] color:UIColor.labelColor];
        _chipLabel2.text = @"No leídos";
        for (UILabel *l in @[_chipLabel1, _chipLabel2]) l.textAlignment = NSTextAlignmentCenter;
        _avatar = [UIView new];
        _avatar.layer.cornerRadius = 20;
        _name = [self label:[UIFont systemFontOfSize:15 weight:UIFontWeightSemibold] color:UIColor.labelColor];
        _name.text = @"Grupo AZA";
        _message = [self label:[UIFont systemFontOfSize:13] color:UIColor.secondaryLabelColor];
        _message.text = @"Así se verán tus chats ✨";
        _inLabel = [self label:[UIFont systemFontOfSize:14] color:UIColor.labelColor];
        _inLabel.text = @"¿Ya viste el vidrio? 😍";
        _outLabel = [self label:[UIFont systemFontOfSize:14] color:UIColor.labelColor];
        _outLabel.text = @"¡Quedó brutal!";
        for (UIView *v in @[_title, _subtitle, _chipLabel1, _chipLabel2, _avatar, _name, _message, _inLabel, _outLabel]) [self addSubview:v];

        _toggleIcon = [UIImageView new];
        _toggleIcon.tintColor = UIColor.secondaryLabelColor;
        _toggleIcon.contentMode = UIViewContentModeCenter;
        [self addSubview:_toggleIcon];
    }
    return self;
}

- (void)setCompact:(BOOL)compact {
    _compact = compact;
    [self setNeedsLayout];
}

- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat w = self.bounds.size.width;
    CGFloat dy = self.compact ? -92 : 0;
    _backdrop.frame = self.bounds;
    [_backdrop setNeedsLayout];
    for (UIView *v in @[_title, _subtitle, _chip1, _chip2, _chipLabel1, _chipLabel2]) v.hidden = self.compact;
    _title.frame = CGRectMake(18, 12, w - 36, 32);
    _subtitle.frame = CGRectMake(18, 42, w - 36, 16);
    _chip1.frame = CGRectMake(18, 68, 72, 28);
    _chip2.frame = CGRectMake(98, 68, 92, 28);
    _chipLabel1.frame = _chip1.frame;
    _chipLabel2.frame = _chip2.frame;
    _toggleIcon.image = [UIImage systemImageNamed:self.compact ? @"chevron.down.circle.fill" : @"chevron.up.circle.fill"];
    _toggleIcon.frame = CGRectMake(w - 40, 8, 32, 32);

    CGFloat sp = LGF(LGK_SPACING);
    _card.frame = CGRectMake(8 + sp, 104 + dy, w - 2 * (8 + sp) - (self.compact ? 34 : 0), 60);
    _avatar.frame = CGRectMake(CGRectGetMinX(_card.frame) + 12, 114 + dy, 40, 40);
    _avatar.backgroundColor = LGAccentColor();
    _name.frame = CGRectMake(CGRectGetMaxX(_avatar.frame) + 12, 116 + dy, w - 170, 19);
    _message.frame = CGRectMake(CGRectGetMaxX(_avatar.frame) + 12, 136 + dy, w - 170, 17);

    // Burbujas de ejemplo
    CGFloat s = LGF(LGK_BUBBLE_SCALE);
    CGFloat r = LGF(LGK_BUBBLE_RADIUS);
    _bubbleIn.fixedRadius = MAX(r, 1);
    _bubbleOut.fixedRadius = MAX(r, 1);
    _bubbleIn.tintOverride = LGC(LGK_OTHER_BUBBLE);
    _bubbleOut.tintOverride = LGC(LGK_MY_BUBBLE);
    CGSize inSize = CGSizeMake(190 * s, 34 * s), outSize = CGSizeMake(130 * s, 34 * s);
    BOOL tail = LGB(LGK_REPLACE_BUBBLES) && LGB(LGK_BUBBLE_TAIL);
    CGFloat t = tail ? 8 : 0;
    _bubbleIn.frame = CGRectMake(14 - t, 176 + dy, inSize.width + t, inSize.height + (tail ? 2 : 0));
    _bubbleOut.frame = CGRectMake(w - 14 - outSize.width, 176 + dy + inSize.height + 8, outSize.width + t, outSize.height + (tail ? 2 : 0));
    _bubbleIn.maskPath = tail ? LGBubblePathWithTail(CGRectMake(t, 0, inSize.width, inSize.height), MAX(r, 1), NO) : nil;
    _bubbleOut.maskPath = tail ? LGBubblePathWithTail(CGRectMake(0, 0, outSize.width, outSize.height), MAX(r, 1), YES) : nil;
    _bubbleOut.gradientTint = LGB(LGK_BUBBLE_GRADIENT);
    _inLabel.font = [UIFont systemFontOfSize:14 * s];
    _outLabel.font = [UIFont systemFontOfSize:14 * s];
    _inLabel.frame = CGRectMake(CGRectGetMinX(_bubbleIn.frame) + t + 12 * s, CGRectGetMinY(_bubbleIn.frame), inSize.width - 24 * s, inSize.height);
    _outLabel.frame = CGRectMake(CGRectGetMinX(_bubbleOut.frame) + 12 * s, CGRectGetMinY(_bubbleOut.frame), outSize.width - 24 * s, outSize.height);

    for (UIView *v in @[_card, _chip1, _chip2, _bubbleIn, _bubbleOut]) [v setNeedsLayout];
}

@end

#pragma mark - Controlador

@interface LGSettingsViewController () <UITextFieldDelegate>
@property (nonatomic, strong) NSArray<LGSection *> *sections;
@property (nonatomic, strong) LGPreviewHeader *preview;
@property (nonatomic, strong) NSLayoutConstraint *previewHeight;
@property (nonatomic, strong, readwrite) UITableView *tableView;
@end

static const CGFloat kHeaderH = 278;
static const CGFloat kHeaderCompactH = 186;
#define LGK_PREVIEW_COMPACT @"LGWA_previewCompact"

@implementation LGSettingsViewController

+ (void)presentFromTopViewController {
    UIViewController *top = LGTopViewController();
    if (!top) return;
    if ([top isKindOfClass:UINavigationController.class] &&
        [((UINavigationController *)top).viewControllers.firstObject isKindOfClass:self]) return;

    LGSettingsViewController *vc = [self new];
    UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:vc];
    nav.modalPresentationStyle = UIModalPresentationPageSheet;
    UISheetPresentationController *sheet = nav.sheetPresentationController;
    sheet.detents = @[UISheetPresentationControllerDetent.mediumDetent, UISheetPresentationControllerDetent.largeDetent];
    sheet.prefersGrabberVisible = YES;
    sheet.selectedDetentIdentifier = UISheetPresentationControllerDetentIdentifierLarge;
    [top presentViewController:nav animated:YES completion:nil];
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"LiquidWA";
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc]
        initWithBarButtonSystemItem:UIBarButtonSystemItemDone target:self action:@selector(close)];

    self.view.backgroundColor = UIColor.systemGroupedBackgroundColor;

    // Vista previa fija arriba: no se mueve al desplazar los ajustes
    BOOL compact = [NSUserDefaults.standardUserDefaults boolForKey:LGK_PREVIEW_COMPACT];
    self.preview = [LGPreviewHeader new];
    self.preview.compact = compact;
    self.preview.translatesAutoresizingMaskIntoConstraints = NO;
    [self.preview addGestureRecognizer:[[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(togglePreview)]];

    self.tableView = [[UITableView alloc] initWithFrame:self.view.bounds style:UITableViewStyleInsetGrouped];
    self.tableView.translatesAutoresizingMaskIntoConstraints = NO;
    self.tableView.dataSource = self;
    self.tableView.delegate = self;
    self.tableView.keyboardDismissMode = UIScrollViewKeyboardDismissModeOnDrag;
    [self.view addSubview:self.tableView];
    [self.view addSubview:self.preview];

    UILayoutGuide *safe = self.view.safeAreaLayoutGuide;
    self.previewHeight = [self.preview.heightAnchor constraintEqualToConstant:compact ? kHeaderCompactH : kHeaderH];
    [NSLayoutConstraint activateConstraints:@[
        [self.preview.topAnchor constraintEqualToAnchor:safe.topAnchor constant:6],
        [self.preview.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:16],
        [self.preview.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-16],
        self.previewHeight,
        [self.tableView.topAnchor constraintEqualToAnchor:self.preview.bottomAnchor constant:4],
        [self.tableView.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [self.tableView.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [self.tableView.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],
    ]];

    LGRow *style = [LGRow new];
    style.type = LGRowSegment; style.title = @"Tipo de vidrio"; style.key = LGK_CLEAR;
    style.options = @[@"Regular", @"Claro"];

    LGRow *themes = [LGRow new];
    themes.type = LGRowThemes; themes.title = @"Tema del fondo"; themes.key = LGK_THEME;

    LGRow *exclude = [LGRow new];
    exclude.type = LGRowText; exclude.title = @"Excluir"; exclude.key = LGK_EXCLUDE;

    NSString *nativeFooter = LGNativeGlassAvailable()
        ? @"Tu iPhone usa el Liquid Glass real de Apple (iOS 26 o posterior)."
        : @"Liquid Glass nativo requiere iOS 26. En tu versión se usa un desenfoque de vidrio equivalente.";

    self.sections = @[
        LGMakeSection(@"General", nativeFooter, @[
            LGSwitchRow(@"Activar LiquidWA", LGK_ENABLED),
            LGSwitchRow(@"Liquid Glass nativo", LGK_NATIVE),
            style,
        ]),
        LGMakeSection(@"Vidrio", @"Con opacidad 0 % y sin color, el vidrio es totalmente transparente.", @[
            LGSliderRow(@"Opacidad", LGK_OPACITY, 0, 1, YES),
            LGSliderRow(@"Desenfoque", LGK_BLUR, 0, 1, YES),
            LGSliderRow(@"Redondeo", LGK_RADIUS, 0, 40, NO),
            LGSliderRow(@"Separación", LGK_SPACING, 0, 20, NO),
            LGPaletteRow(@"Color del vidrio", LGK_TINT, YES),
            LGSwitchRow(@"Bordes brillantes", LGK_BORDERS),
            LGSwitchRow(@"Sombra suave", LGK_SHADOW),
            LGSwitchRow(@"Brillo que se mueve al inclinar", LGK_MOTION_SHEEN),
        ]),
        LGMakeSection(@"Fondo", @"Al elegir un color superior o inferior se activa el tema Personalizado. «Tema según la hora»: Océano por la mañana, Verde por la tarde, Atardecer al caer el sol, Morado de noche y OLED (negro puro, ahorra batería) de madrugada.", @[
            themes,
            LGColorWellRow(@"Color superior", LGK_BG_TOP),
            LGColorWellRow(@"Color inferior", LGK_BG_BOTTOM),
            LGSwitchRow(@"Fondo degradado", LGK_GRADIENT),
            LGSwitchRow(@"Fondo animado", LGK_ANIMATED),
            LGSwitchRow(@"Colores aurora", LGK_AURORA),
            LGSwitchRow(@"Tema según la hora", LGK_AUTO_THEME),
        ]),
        LGMakeSection(@"Chat", @"«Forma idéntica a WhatsApp»: la burbuja de vidrio copia el redondeo, las esquinas y la colita reales de cada burbuja; solo cambia el material. Si la apagas, se usa el estilo LiquidWA (tu «Redondeo de burbuja» y una colita propia). «Reemplazar colores» quita el verde/gris de WhatsApp para usar tus colores; si lo apagas, «Color original» decide cuánto se ve.", @[
            LGSwitchRow(@"Burbujas de vidrio", LGK_CHAT_BUBBLES),
            LGSwitchRow(@"Reemplazar colores de WhatsApp", LGK_REPLACE_BUBBLES),
            LGSwitchRow(@"Forma idéntica a WhatsApp", LGK_BUBBLE_TAIL),
            LGSwitchRow(@"Degradado en mis burbujas", LGK_BUBBLE_GRADIENT),
            LGSliderRow(@"Tamaño de burbuja", LGK_BUBBLE_SCALE, 0.8, 1.2, YES),
            LGSliderRow(@"Redondeo de burbuja", LGK_BUBBLE_RADIUS, 4, 30, NO),
            LGSliderRow(@"Color original (sin reemplazar)", LGK_BUBBLE_KEEP, 0, 1, YES),
            LGPaletteRow(@"Mis burbujas", LGK_MY_BUBBLE, YES),
            LGPaletteRow(@"Burbujas recibidas", LGK_OTHER_BUBBLE, YES),
            LGSwitchRow(@"Barra de escribir de vidrio", LGK_CHAT_COMPOSER),
            LGSwitchRow(@"Fondo del tema en el chat", LGK_CHAT_BG),
        ]),
        LGMakeSection(@"Elementos", @"Algunos cambios, sobre todo al desactivar, se ven completos después de reiniciar WhatsApp.", @[
            LGSwitchRow(@"Chats en tarjetas flotantes", LGK_CARDS),
            LGSwitchRow(@"Resaltar chats no leídos", LGK_UNREAD_GLOW),
            LGSwitchRow(@"Filtros en cápsula", LGK_CHIPS),
            LGSwitchRow(@"Ajustes de WhatsApp en vidrio", LGK_GROUPED),
            LGSwitchRow(@"Barras superiores de vidrio", LGK_BARS),
            LGSwitchRow(@"Barra de pestañas en cápsula", LGK_TAB),
            LGSwitchRow(@"Buscador de vidrio", LGK_SEARCH),
        ]),
        LGMakeSection(@"Abrir ajustes", @"Siempre puedes abrir este panel manteniendo 3 dedos sobre la pantalla.", @[
            LGSwitchRow(@"Botón flotante", LGK_FLOAT_BUTTON),
            LGSwitchRow(@"Apartar botón al desplazar", LGK_FLOAT_AUTOHIDE),
            LGSwitchRow(@"Agitar para abrir", LGK_SHAKE),
        ]),
        LGMakeSection(@"Compartir tema", @"Copia tu tema como código para pasarlo a otra persona, o pega uno que te hayan enviado.", @[
            LGActionRow(@"Copiar mi tema", @selector(exportTheme), NO),
            LGActionRow(@"Pegar tema del portapapeles", @selector(importTheme), NO),
        ]),
        LGMakeSection(@"Avanzado", @"Si una pantalla se ve rara, abre este panel desde ella, toca «Copiar clases de la pantalla» y escribe en «Excluir» una palabra de esa clase (separadas por comas).", @[
            exclude,
            LGActionRow(@"Copiar clases de la pantalla", @selector(copyClasses), NO),
            LGActionRow(@"Restablecer ajustes", @selector(resetPrefs), YES),
            LGActionRow(@"Reiniciar WhatsApp", @selector(restartApp), YES),
        ]),
        LGMakeSection(nil, @"LiquidWA 2.6 · Desarrollado por AZA", @[]),
    ];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [NSNotificationCenter.defaultCenter postNotificationName:LGSettingsVisibilityNotification object:nil userInfo:@{@"visible": @YES}];
}

- (void)viewDidDisappear:(BOOL)animated {
    [super viewDidDisappear:animated];
    [NSNotificationCenter.defaultCenter postNotificationName:LGSettingsVisibilityNotification object:nil userInfo:@{@"visible": @NO}];
}

- (void)togglePreview {
    BOOL compact = !self.preview.compact;
    [NSUserDefaults.standardUserDefaults setBool:compact forKey:LGK_PREVIEW_COMPACT];
    [[[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleLight] impactOccurred];
    self.previewHeight.constant = compact ? kHeaderCompactH : kHeaderH;
    [UIView animateWithDuration:0.35 delay:0 usingSpringWithDamping:0.85 initialSpringVelocity:0.3 options:0 animations:^{
        self.preview.compact = compact;
        [self.view layoutIfNeeded];
        [self.preview layoutIfNeeded];
    } completion:nil];
}



- (void)close {
    [self.view endEditing:YES];
    [self dismissViewControllerAnimated:YES completion:nil];
}

- (void)previewChanged {
    [self.preview setNeedsLayout];
    for (UIView *v in self.preview.subviews) [v setNeedsLayout];
}

- (void)reloadKeepingScroll {
    CGPoint off = self.tableView.contentOffset;
    [self.tableView reloadData];
    [self.tableView layoutIfNeeded];
    self.tableView.contentOffset = off;
}

#pragma mark Tabla

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tv { return self.sections.count; }
- (NSInteger)tableView:(UITableView *)tv numberOfRowsInSection:(NSInteger)s { return self.sections[s].rows.count; }
- (NSString *)tableView:(UITableView *)tv titleForHeaderInSection:(NSInteger)s { return self.sections[s].title; }
- (NSString *)tableView:(UITableView *)tv titleForFooterInSection:(NSInteger)s { return self.sections[s].footer; }

- (CGFloat)tableView:(UITableView *)tv heightForRowAtIndexPath:(NSIndexPath *)ip {
    LGRowType t = self.sections[ip.section].rows[ip.row].type;
    return (t == LGRowPalette || t == LGRowThemes) ? 92 : UITableViewAutomaticDimension;
}

- (NSString *)sliderTitle:(LGRow *)row value:(CGFloat)v {
    return row.percent ? [NSString stringWithFormat:@"%@ · %d %%", row.title, (int)lround(v * 100)]
                       : [NSString stringWithFormat:@"%@ · %d pt", row.title, (int)lround(v)];
}

- (UIScrollView *)swatchStripInCell:(UITableViewCell *)cell title:(NSString *)title {
    cell.textLabel.text = nil;
    UILabel *l = [UILabel new];
    l.text = title;
    l.font = [UIFont systemFontOfSize:17];
    l.translatesAutoresizingMaskIntoConstraints = NO;
    [cell.contentView addSubview:l];

    UIScrollView *strip = [UIScrollView new];
    strip.showsHorizontalScrollIndicator = NO;
    strip.translatesAutoresizingMaskIntoConstraints = NO;
    [cell.contentView addSubview:strip];

    UILayoutGuide *m = cell.contentView.layoutMarginsGuide;
    [NSLayoutConstraint activateConstraints:@[
        [l.leadingAnchor constraintEqualToAnchor:m.leadingAnchor],
        [l.trailingAnchor constraintEqualToAnchor:m.trailingAnchor],
        [l.topAnchor constraintEqualToAnchor:cell.contentView.topAnchor constant:10],
        [strip.leadingAnchor constraintEqualToAnchor:cell.contentView.leadingAnchor],
        [strip.trailingAnchor constraintEqualToAnchor:cell.contentView.trailingAnchor],
        [strip.topAnchor constraintEqualToAnchor:l.bottomAnchor constant:6],
        [strip.heightAnchor constraintEqualToConstant:44],
    ]];
    return strip;
}

- (UIButton *)swatch:(CGFloat)x selected:(BOOL)selected {
    UIButton *b = [UIButton buttonWithType:UIButtonTypeCustom];
    b.frame = CGRectMake(x, 6, 32, 32);
    b.layer.cornerRadius = 16;
    b.clipsToBounds = YES;
    b.layer.borderWidth = selected ? 3 : 1;
    b.layer.borderColor = selected ? UIColor.labelColor.CGColor : [UIColor colorWithWhite:0.5 alpha:0.35].CGColor;
    return b;
}

- (void)buildPalette:(LGRow *)row inCell:(UITableViewCell *)cell {
    UIScrollView *strip = [self swatchStripInCell:cell title:row.title];
    NSString *current = [LGPrefs stringFor:row.key];
    CGFloat x = 16;
    if (row.allowsNone) {
        UIButton *none = [self swatch:x selected:current.length == 0];
        none.backgroundColor = UIColor.systemBackgroundColor;
        [none setImage:[UIImage systemImageNamed:@"nosign"] forState:UIControlStateNormal];
        none.tintColor = UIColor.secondaryLabelColor;
        none.accessibilityIdentifier = @"";
        objc_setAssociatedObject(none, &kLGRowKey, row, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        [none addTarget:self action:@selector(swatchTapped:) forControlEvents:UIControlEventTouchUpInside];
        [strip addSubview:none];
        x += 42;

        // Color del tema (se adapta solo al cambiar de tema)
        UIButton *theme = [self swatch:x selected:[current isEqualToString:@"theme"]];
        CAGradientLayer *gl = [CAGradientLayer layer];
        gl.frame = CGRectMake(0, 0, 32, 32);
        NSArray<UIColor *> *tc = LGThemeColors(LGPrefs.theme, self.traitCollection.userInterfaceStyle == UIUserInterfaceStyleDark);
        gl.colors = @[(id)tc[2].CGColor, (id)tc[3].CGColor];
        gl.startPoint = CGPointMake(0, 0);
        gl.endPoint = CGPointMake(1, 1);
        [theme.layer insertSublayer:gl atIndex:0];
        [theme setImage:[UIImage systemImageNamed:@"paintpalette.fill"] forState:UIControlStateNormal];
        theme.tintColor = UIColor.whiteColor;
        theme.accessibilityIdentifier = @"theme";
        objc_setAssociatedObject(theme, &kLGRowKey, row, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        [theme addTarget:self action:@selector(swatchTapped:) forControlEvents:UIControlEventTouchUpInside];
        [strip addSubview:theme];
        x += 42;
    }
    BOOL matched = current.length == 0 || [current isEqualToString:@"theme"];
    for (NSString *hex in LGPaletteHexes()) {
        BOOL sel = [hex caseInsensitiveCompare:current] == NSOrderedSame;
        matched |= sel;
        UIButton *b = [self swatch:x selected:sel];
        b.backgroundColor = LGColorFromHex(hex);
        b.accessibilityIdentifier = hex;
        objc_setAssociatedObject(b, &kLGRowKey, row, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        [b addTarget:self action:@selector(swatchTapped:) forControlEvents:UIControlEventTouchUpInside];
        [strip addSubview:b];
        x += 42;
    }
    // Color libre con el selector del sistema
    UIColorWell *well = [[UIColorWell alloc] initWithFrame:CGRectMake(x, 6, 32, 32)];
    well.supportsAlpha = NO;
    well.title = row.title;
    if (!matched) well.selectedColor = LGColorFromHex(current);
    objc_setAssociatedObject(well, &kLGRowKey, row, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    [well addTarget:self action:@selector(wellChanged:) forControlEvents:UIControlEventValueChanged];
    [strip addSubview:well];
    x += 48;
    strip.contentSize = CGSizeMake(x, 44);
}

- (void)buildThemes:(LGRow *)row inCell:(UITableViewCell *)cell {
    UIScrollView *strip = [self swatchStripInCell:cell title:[NSString stringWithFormat:@"%@ · %@", row.title, LGThemeNames()[LGPrefs.theme]]];
    BOOL dark = self.traitCollection.userInterfaceStyle == UIUserInterfaceStyleDark;
    CGFloat x = 16;
    for (NSInteger i = 0; i < (NSInteger)LGThemeNames().count; i++) {
        UIButton *b = [self swatch:x selected:LGPrefs.theme == i];
        NSArray<UIColor *> *c = LGThemeColors(i, dark);
        CAGradientLayer *g = [CAGradientLayer layer];
        g.frame = CGRectMake(0, 0, 32, 32);
        g.colors = @[(id)c[0].CGColor, (id)c[2].CGColor, (id)c[1].CGColor];
        [b.layer insertSublayer:g atIndex:0];
        b.tag = i;
        [b addTarget:self action:@selector(themeTapped:) forControlEvents:UIControlEventTouchUpInside];
        [strip addSubview:b];
        x += 42;
    }
    strip.contentSize = CGSizeMake(x + 8, 44);
}

- (UITableViewCell *)tableView:(UITableView *)tv cellForRowAtIndexPath:(NSIndexPath *)ip {
    LGRow *row = self.sections[ip.section].rows[ip.row];
    UITableViewCell *cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleValue1 reuseIdentifier:nil];
    cell.selectionStyle = UITableViewCellSelectionStyleNone;
    cell.textLabel.text = row.title;
    cell.textLabel.adjustsFontSizeToFitWidth = YES;
    cell.textLabel.minimumScaleFactor = 0.75;
    NSInteger tag = ip.section * 1000 + ip.row;

    switch (row.type) {
        case LGRowSwitch: {
            UISwitch *sw = [UISwitch new];
            sw.on = LGB(row.key);
            sw.onTintColor = LGAccentColor();
            sw.tag = tag;
            [sw addTarget:self action:@selector(switchChanged:) forControlEvents:UIControlEventValueChanged];
            cell.accessoryView = sw;
            break;
        }
        case LGRowSlider: {
            CGFloat v = LGF(row.key);
            cell.textLabel.text = [self sliderTitle:row value:v];
            UISlider *sl = [[UISlider alloc] initWithFrame:CGRectMake(0, 0, 140, 30)];
            sl.minimumValue = row.min;
            sl.maximumValue = row.max;
            sl.value = v;
            sl.minimumTrackTintColor = LGAccentColor();
            sl.tag = tag;
            [sl addTarget:self action:@selector(sliderChanged:) forControlEvents:UIControlEventValueChanged];
            [sl addTarget:self action:@selector(sliderFinished:)
                forControlEvents:UIControlEventTouchUpInside | UIControlEventTouchUpOutside | UIControlEventTouchCancel];
            cell.accessoryView = sl;
            break;
        }
        case LGRowPalette:
            [self buildPalette:row inCell:cell];
            break;
        case LGRowThemes:
            [self buildThemes:row inCell:cell];
            break;
        case LGRowColorWell: {
            UIColorWell *well = [[UIColorWell alloc] initWithFrame:CGRectMake(0, 0, 32, 32)];
            well.supportsAlpha = NO;
            well.title = row.title;
            well.selectedColor = LGC(row.key);
            objc_setAssociatedObject(well, &kLGRowKey, row, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            [well addTarget:self action:@selector(wellChanged:) forControlEvents:UIControlEventValueChanged];
            cell.accessoryView = well;
            break;
        }
        case LGRowSegment: {
            UISegmentedControl *seg = [[UISegmentedControl alloc] initWithItems:row.options];
            seg.selectedSegmentIndex = LGB(row.key) ? 1 : 0;
            seg.tag = tag;
            [seg addTarget:self action:@selector(segmentChanged:) forControlEvents:UIControlEventValueChanged];
            cell.accessoryView = seg;
            break;
        }
        case LGRowText: {
            UITextField *tf = [[UITextField alloc] initWithFrame:CGRectMake(0, 0, 190, 30)];
            tf.text = [LGPrefs stringFor:row.key];
            tf.placeholder = @"Palabra1, Palabra2";
            tf.textAlignment = NSTextAlignmentRight;
            tf.autocorrectionType = UITextAutocorrectionTypeNo;
            tf.autocapitalizationType = UITextAutocapitalizationTypeNone;
            tf.returnKeyType = UIReturnKeyDone;
            tf.clearButtonMode = UITextFieldViewModeWhileEditing;
            tf.delegate = self;
            tf.tag = tag;
            cell.accessoryView = tf;
            break;
        }
        case LGRowAction: {
            cell.selectionStyle = UITableViewCellSelectionStyleDefault;
            cell.textLabel.textColor = row.destructive ? UIColor.systemRedColor : LGAccentColor();
            break;
        }
    }
    return cell;
}

- (void)tableView:(UITableView *)tv didSelectRowAtIndexPath:(NSIndexPath *)ip {
    [tv deselectRowAtIndexPath:ip animated:YES];
    LGRow *row = self.sections[ip.section].rows[ip.row];
    if (row.type == LGRowAction && row.action) {
        ((void (*)(id, SEL))[self methodForSelector:row.action])(self, row.action);
    }
}

- (LGRow *)rowForTag:(NSInteger)tag {
    return self.sections[tag / 1000].rows[tag % 1000];
}

#pragma mark Controles

- (void)haptic {
    [[[UISelectionFeedbackGenerator alloc] init] selectionChanged];
}

- (void)switchChanged:(UISwitch *)sw {
    LGRow *row = [self rowForTag:sw.tag];
    [LGPrefs savePref:@(sw.on) forKey:row.key notify:YES];
    [self previewChanged];
}

- (void)sliderChanged:(UISlider *)sl {
    LGRow *row = [self rowForTag:sl.tag];
    CGFloat v = row.percent ? roundf(sl.value * 100) / 100 : roundf(sl.value);
    if (fabs(v - LGF(row.key)) < 0.001) return;
    [LGPrefs savePref:@(v) forKey:row.key notify:NO]; // vista previa en vivo, sin repintar toda la app
    UITableViewCell *cell = [self.tableView cellForRowAtIndexPath:[NSIndexPath indexPathForRow:sl.tag % 1000 inSection:sl.tag / 1000]];
    cell.textLabel.text = [self sliderTitle:row value:v];
    [self previewChanged];
}

- (void)sliderFinished:(UISlider *)sl {
    [LGPrefs notifyChanged];
}

- (void)segmentChanged:(UISegmentedControl *)seg {
    LGRow *row = [self rowForTag:seg.tag];
    [LGPrefs savePref:@(seg.selectedSegmentIndex == 1) forKey:row.key notify:YES];
    [self previewChanged];
}

- (void)swatchTapped:(UIButton *)b {
    LGRow *row = objc_getAssociatedObject(b, &kLGRowKey);
    [self haptic];
    [LGPrefs savePref:(b.accessibilityIdentifier ?: @"") forKey:row.key notify:YES];
    [self previewChanged];
    [self reloadKeepingScroll];
}

- (void)wellChanged:(UIColorWell *)well {
    LGRow *row = objc_getAssociatedObject(well, &kLGRowKey);
    if (!well.selectedColor) return;
    [LGPrefs savePref:LGHexFromColor(well.selectedColor) forKey:row.key notify:NO];
    if ([row.key isEqualToString:LGK_BG_TOP] || [row.key isEqualToString:LGK_BG_BOTTOM]) {
        [LGPrefs savePref:@5 forKey:LGK_THEME notify:NO];
    }
    [LGPrefs notifyChanged];
    [self previewChanged];
}

- (void)themeTapped:(UIButton *)b {
    [self haptic];
    [LGPrefs savePref:@NO forKey:LGK_AUTO_THEME notify:NO];   // elegir a mano apaga el modo automático
    [LGPrefs savePref:@(b.tag) forKey:LGK_THEME notify:YES];
    [self previewChanged];
    [self reloadKeepingScroll];
}

- (BOOL)textFieldShouldReturn:(UITextField *)tf {
    [tf resignFirstResponder];
    return YES;
}

- (void)textFieldDidEndEditing:(UITextField *)tf {
    LGRow *row = [self rowForTag:tf.tag];
    [LGPrefs savePref:(tf.text ?: @"") forKey:row.key notify:YES];
}

#pragma mark Acciones

- (void)exportTheme {
    UIPasteboard.generalPasteboard.string = [LGPrefs exportTheme];
    [self alert:@"Tema copiado" message:@"El código de tu tema está en el portapapeles. Envíalo y la otra persona lo pega con «Pegar tema»."];
}

- (void)importTheme {
    NSString *code = UIPasteboard.generalPasteboard.string ?: @"";
    if ([LGPrefs importTheme:code]) {
        [self previewChanged];
        [self reloadKeepingScroll];
        [self alert:@"Tema aplicado ✨" message:nil];
    } else {
        [self alert:@"No hay tema" message:@"Copia primero un código que empiece por LIQUIDWA1:"];
    }
}

- (void)collectFrom:(UIViewController *)vc into:(NSMutableOrderedSet *)out {
    if (!vc || vc == self.navigationController) return;
    [out addObject:[@"VC: " stringByAppendingString:NSStringFromClass(vc.class)]];
    if (vc.isViewLoaded && vc.view.window) [self collectViews:vc.view owner:vc into:out depth:0];
    if ([vc isKindOfClass:UITabBarController.class]) {
        [self collectFrom:((UITabBarController *)vc).selectedViewController into:out];
    } else if ([vc isKindOfClass:UINavigationController.class]) {
        [self collectFrom:((UINavigationController *)vc).topViewController into:out];
    } else {
        for (UIViewController *child in vc.childViewControllers) [self collectFrom:child into:out];
    }
    if (vc.presentedViewController && vc.presentedViewController != self.navigationController)
        [self collectFrom:vc.presentedViewController into:out];
}

- (void)collectViews:(UIView *)v owner:(UIViewController *)owner into:(NSMutableOrderedSet *)out depth:(int)depth {
    UIViewController *vc = LGViewControllerForView(v);
    if (vc && vc != owner && v == vc.view) return;
    NSString *cn = NSStringFromClass(v.class);
    if ([v isKindOfClass:UITableView.class] || [v isKindOfClass:UICollectionView.class]) {
        CGFloat a = v.backgroundColor ? CGColorGetAlpha(v.backgroundColor.CGColor) : 0;
        [out addObject:[NSString stringWithFormat:@"  Lista: %@ (fondo %.2f, %@)", cn, a,
                        (v.transform.d < 0 || v.transform.a < 0) ? @"invertida" : @"normal"]];
    } else if ([v isKindOfClass:UITableViewCell.class] || [v isKindOfClass:UICollectionViewCell.class]) {
        [out addObject:[@"    Celda: " stringByAppendingString:cn]];
    } else if (depth > 0 && ([cn rangeOfString:@"Bubble" options:NSCaseInsensitiveSearch].location != NSNotFound ||
                             [cn rangeOfString:@"Input" options:NSCaseInsensitiveSearch].location != NSNotFound ||
                             [cn rangeOfString:@"Composer" options:NSCaseInsensitiveSearch].location != NSNotFound)) {
        [out addObject:[@"      Vista: " stringByAppendingString:cn]];
    }
    for (UIView *s in v.subviews) [self collectViews:s owner:owner into:out depth:depth + 1];
}

- (void)copyClasses {
    NSMutableOrderedSet *out = [NSMutableOrderedSet orderedSet];
    UIViewController *root = self.navigationController.presentingViewController;
    while (root.parentViewController) root = root.parentViewController;
    [self collectFrom:root into:out];
    UIPasteboard.generalPasteboard.string = [out.array componentsJoinedByString:@"\n"];
    [self alert:@"Copiado" message:[NSString stringWithFormat:@"%lu líneas copiadas al portapapeles.", (unsigned long)out.count]];
}

- (void)resetPrefs {
    UIAlertController *a = [UIAlertController alertControllerWithTitle:@"¿Restablecer?"
        message:@"Todos los ajustes de LiquidWA vuelven a sus valores originales." preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"Cancelar" style:UIAlertActionStyleCancel handler:nil]];
    [a addAction:[UIAlertAction actionWithTitle:@"Restablecer" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *x) {
        [LGPrefs resetAll];
        [self previewChanged];
        [self reloadKeepingScroll];
    }]];
    [self presentViewController:a animated:YES completion:nil];
}

- (void)restartApp {
    UIAlertController *a = [UIAlertController alertControllerWithTitle:@"Reiniciar WhatsApp"
        message:@"WhatsApp se cerrará. Ábrelo de nuevo para ver todos los cambios." preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"Cancelar" style:UIAlertActionStyleCancel handler:nil]];
    [a addAction:[UIAlertAction actionWithTitle:@"Cerrar ahora" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *x) {
        [NSUserDefaults.standardUserDefaults synchronize];
        exit(0);
    }]];
    [self presentViewController:a animated:YES completion:nil];
}

- (void)alert:(NSString *)title message:(NSString *)msg {
    UIAlertController *a = [UIAlertController alertControllerWithTitle:title message:msg preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:nil]];
    [self presentViewController:a animated:YES completion:nil];
}

@end
