// LiquidWA — panel de ajustes dentro de WhatsApp
// Por AZA

#import "LGSettingsViewController.h"
#import "LGCore.h"

typedef NS_ENUM(NSInteger, LGRowType) {
    LGRowSwitch,
    LGRowSlider,
    LGRowChoice,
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
@property (nonatomic) NSInteger choice;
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
static LGRow *LGActionRow(NSString *t, SEL a, BOOL destructive) {
    LGRow *r = [LGRow new]; r.type = LGRowAction; r.title = t; r.action = a; r.destructive = destructive; return r;
}
static LGSection *LGMakeSection(NSString *title, NSString *footer, NSArray *rows) {
    LGSection *s = [LGSection new]; s.title = title; s.footer = footer; s.rows = rows; return s;
}

#pragma mark - Vista previa

@interface LGPreviewHeader : UIView
@end

@implementation LGPreviewHeader {
    LGBackdropView *_backdrop;
    LGGlassView *_card, *_chip1, *_chip2;
    UILabel *_title, *_subtitle, *_name, *_message, *_chipLabel1, *_chipLabel2;
    UIView *_avatar;
}

- (UILabel *)label:(UIFont *)font color:(UIColor *)c {
    UILabel *l = [UILabel new];
    l.font = font;
    l.textColor = c;
    [self addSubview:l];
    return l;
}

- (instancetype)initWithFrame:(CGRect)frame {
    if ((self = [super initWithFrame:frame])) {
        self.clipsToBounds = YES;
        self.layer.cornerRadius = 24;
        self.layer.cornerCurve = kCACornerCurveContinuous;
        _backdrop = [LGBackdropView new];
        [self addSubview:_backdrop];

        _title = [self label:[UIFont systemFontOfSize:28 weight:UIFontWeightBold] color:UIColor.labelColor];
        _title.text = @"LiquidWA";
        _subtitle = [self label:[UIFont systemFontOfSize:13 weight:UIFontWeightMedium] color:UIColor.secondaryLabelColor];
        _subtitle.text = @"Cristal líquido para WhatsApp · por AZA";

        _chip1 = [LGGlassView new]; _chip1.capsule = YES; _chip1.highlighted = YES; [self addSubview:_chip1];
        _chip2 = [LGGlassView new]; _chip2.capsule = YES; [self addSubview:_chip2];
        _chipLabel1 = [self label:[UIFont systemFontOfSize:13 weight:UIFontWeightSemibold] color:UIColor.labelColor];
        _chipLabel1.text = @"Todos";
        _chipLabel1.textAlignment = NSTextAlignmentCenter;
        _chipLabel2 = [self label:[UIFont systemFontOfSize:13 weight:UIFontWeightMedium] color:UIColor.labelColor];
        _chipLabel2.text = @"No leídos";
        _chipLabel2.textAlignment = NSTextAlignmentCenter;

        _card = [LGGlassView new];
        [self addSubview:_card];
        _avatar = [UIView new];
        _avatar.layer.cornerRadius = 22;
        [self addSubview:_avatar];
        _name = [self label:[UIFont systemFontOfSize:16 weight:UIFontWeightSemibold] color:UIColor.labelColor];
        _name.text = @"Grupo AZA";
        _message = [self label:[UIFont systemFontOfSize:14] color:UIColor.secondaryLabelColor];
        _message.text = @"Así se verán tus chats ✨";

        // Las etiquetas deben quedar por encima del cristal
        for (UIView *v in @[_chipLabel1, _chipLabel2, _avatar, _name, _message]) [self bringSubviewToFront:v];
    }
    return self;
}

- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat w = self.bounds.size.width;
    _backdrop.frame = self.bounds;
    [_backdrop setNeedsLayout];
    _title.frame = CGRectMake(20, 16, w - 40, 34);
    _subtitle.frame = CGRectMake(20, 48, w - 40, 18);
    _chip1.frame = CGRectMake(20, 78, 72, 30);
    _chip2.frame = CGRectMake(100, 78, 96, 30);
    _chipLabel1.frame = _chip1.frame;
    _chipLabel2.frame = _chip2.frame;
    CGFloat sp = LGPrefs.spacing;
    _card.frame = CGRectMake(8 + sp, 120, w - 2 * (8 + sp), 68);
    _avatar.frame = CGRectMake(CGRectGetMinX(_card.frame) + 12, 132, 44, 44);
    _avatar.backgroundColor = LGAccentColor();
    _name.frame = CGRectMake(CGRectGetMaxX(_avatar.frame) + 12, 134, w - 140, 20);
    _message.frame = CGRectMake(CGRectGetMaxX(_avatar.frame) + 12, 156, w - 140, 18);
    for (UIView *v in @[_card, _chip1, _chip2]) [v setNeedsLayout];
}

@end

#pragma mark - Controlador

@interface LGSettingsViewController () <UITextFieldDelegate>
@property (nonatomic, strong) NSArray<LGSection *> *sections;
@property (nonatomic, strong) LGPreviewHeader *preview;
@end

@implementation LGSettingsViewController

+ (void)presentFromTopViewController {
    UIViewController *top = LGTopViewController();
    if (!top) return;
    if ([top isKindOfClass:UINavigationController.class] &&
        [((UINavigationController *)top).viewControllers.firstObject isKindOfClass:self]) return;

    LGSettingsViewController *vc = [[self alloc] initWithStyle:UITableViewStyleInsetGrouped];
    UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:vc];
    nav.modalPresentationStyle = UIModalPresentationPageSheet;
    UISheetPresentationController *sheet = nav.sheetPresentationController;
    sheet.detents = @[UISheetPresentationControllerDetent.mediumDetent, UISheetPresentationControllerDetent.largeDetent];
    sheet.prefersGrabberVisible = YES;
    [top presentViewController:nav animated:YES completion:nil];
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"LiquidWA";
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc]
        initWithBarButtonSystemItem:UIBarButtonSystemItemDone target:self action:@selector(close)];

    self.preview = [[LGPreviewHeader alloc] initWithFrame:CGRectMake(0, 0, self.view.bounds.size.width, 204)];
    UIView *wrap = [[UIView alloc] initWithFrame:CGRectMake(0, 0, self.view.bounds.size.width, 216)];
    [wrap addSubview:self.preview];
    self.tableView.tableHeaderView = wrap;
    self.tableView.keyboardDismissMode = UIScrollViewKeyboardDismissModeOnDrag;

    LGRow *style = [LGRow new];
    style.type = LGRowSegment; style.title = @"Cristal"; style.key = LGK_CLEAR;
    style.options = @[@"Regular", @"Claro"];

    NSMutableArray *themeRows = [NSMutableArray array];
    [LGThemeNames() enumerateObjectsUsingBlock:^(NSString *name, NSUInteger i, BOOL *stop) {
        LGRow *r = [LGRow new]; r.type = LGRowChoice; r.title = name; r.key = LGK_THEME; r.choice = i;
        [themeRows addObject:r];
    }];

    LGRow *exclude = [LGRow new];
    exclude.type = LGRowText; exclude.title = @"Excluir"; exclude.key = LGK_EXCLUDE;

    NSString *nativeFooter = LGNativeGlassAvailable()
        ? @"Tu iPhone tiene iOS 26: se usa el Liquid Glass real de Apple."
        : @"Liquid Glass nativo requiere iOS 26. En tu versión se usa un desenfoque de cristal equivalente.";

    self.sections = @[
        LGMakeSection(@"General", nativeFooter, @[
            LGSwitchRow(@"Activar LiquidWA", LGK_ENABLED),
            LGSwitchRow(@"Liquid Glass nativo (iOS 26)", LGK_NATIVE),
            style,
        ]),
        LGMakeSection(@"Cristal", nil, @[
            LGSliderRow(@"Transparencia", LGK_TRANSP, 0, 1, YES),
            LGSliderRow(@"Redondeo", LGK_RADIUS, 0, 40, NO),
            LGSliderRow(@"Separación", LGK_SPACING, 0, 20, NO),
            LGSwitchRow(@"Bordes brillantes", LGK_BORDERS),
        ]),
        LGMakeSection(@"Color del fondo", nil, themeRows),
        LGMakeSection(@"Elementos", @"Algunos cambios (sobre todo al desactivar) se ven por completo después de reiniciar WhatsApp.", @[
            LGSwitchRow(@"Chats en tarjetas flotantes", LGK_CARDS),
            LGSwitchRow(@"Filtros en cápsula", LGK_CHIPS),
            LGSwitchRow(@"Fondo degradado", LGK_GRADIENT),
            LGSwitchRow(@"Ajustes de WhatsApp en cristal", LGK_GROUPED),
            LGSwitchRow(@"Barras superiores de cristal", LGK_BARS),
            LGSwitchRow(@"Barra de pestañas en cápsula", LGK_TAB),
            LGSwitchRow(@"Buscador de cristal", LGK_SEARCH),
        ]),
        LGMakeSection(@"Avanzado", @"Si alguna pantalla se ve rara, usa «Copiar clases de la pantalla» desde ella y escribe una palabra de esa clase en «Excluir» (separadas por comas).", @[
            exclude,
            LGActionRow(@"Copiar clases de la pantalla", @selector(copyClasses), NO),
            LGActionRow(@"Restablecer ajustes", @selector(resetPrefs), YES),
            LGActionRow(@"Reiniciar WhatsApp", @selector(restartApp), YES),
        ]),
        LGMakeSection(nil, @"LiquidWA 1.0 · Desarrollado por AZA", @[]),
    ];
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    UIView *wrap = self.tableView.tableHeaderView;
    CGFloat w = self.tableView.bounds.size.width;
    CGFloat margin = self.tableView.layoutMargins.left;
    if (wrap.bounds.size.width != w) {
        wrap.frame = CGRectMake(0, 0, w, 216);
        self.tableView.tableHeaderView = wrap;
    }
    self.preview.frame = CGRectMake(margin, 8, w - 2 * margin, 204);
}

- (void)close {
    [self.view endEditing:YES];
    [self dismissViewControllerAnimated:YES completion:nil];
}

- (void)previewChanged {
    [self.preview setNeedsLayout];
    for (UIView *v in self.preview.subviews) [v setNeedsLayout];
}

#pragma mark Tabla

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tv { return self.sections.count; }
- (NSInteger)tableView:(UITableView *)tv numberOfRowsInSection:(NSInteger)s { return self.sections[s].rows.count; }
- (NSString *)tableView:(UITableView *)tv titleForHeaderInSection:(NSInteger)s { return self.sections[s].title; }
- (NSString *)tableView:(UITableView *)tv titleForFooterInSection:(NSInteger)s { return self.sections[s].footer; }

- (NSString *)sliderTitle:(LGRow *)row value:(CGFloat)v {
    return row.percent ? [NSString stringWithFormat:@"%@ · %d%%", row.title, (int)lround(v * 100)]
                       : [NSString stringWithFormat:@"%@ · %d pt", row.title, (int)lround(v)];
}

- (UITableViewCell *)tableView:(UITableView *)tv cellForRowAtIndexPath:(NSIndexPath *)ip {
    LGRow *row = self.sections[ip.section].rows[ip.row];
    UITableViewCell *cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleValue1 reuseIdentifier:nil];
    cell.selectionStyle = UITableViewCellSelectionStyleNone;
    cell.textLabel.text = row.title;
    NSInteger tag = ip.section * 1000 + ip.row;

    switch (row.type) {
        case LGRowSwitch: {
            UISwitch *sw = [UISwitch new];
            sw.on = [[LGPrefs objectForKey:row.key] boolValue];
            sw.onTintColor = LGAccentColor();
            sw.tag = tag;
            [sw addTarget:self action:@selector(switchChanged:) forControlEvents:UIControlEventValueChanged];
            cell.accessoryView = sw;
            break;
        }
        case LGRowSlider: {
            CGFloat v = [[LGPrefs objectForKey:row.key] doubleValue];
            cell.textLabel.text = [self sliderTitle:row value:v];
            UISlider *sl = [[UISlider alloc] initWithFrame:CGRectMake(0, 0, 150, 30)];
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
        case LGRowChoice: {
            cell.selectionStyle = UITableViewCellSelectionStyleDefault;
            cell.accessoryType = (LGPrefs.theme == row.choice) ? UITableViewCellAccessoryCheckmark : UITableViewCellAccessoryNone;
            cell.tintColor = LGAccentColor();
            break;
        }
        case LGRowSegment: {
            UISegmentedControl *seg = [[UISegmentedControl alloc] initWithItems:row.options];
            seg.selectedSegmentIndex = [[LGPrefs objectForKey:row.key] boolValue] ? 1 : 0;
            seg.tag = tag;
            [seg addTarget:self action:@selector(segmentChanged:) forControlEvents:UIControlEventValueChanged];
            cell.accessoryView = seg;
            break;
        }
        case LGRowText: {
            UITextField *tf = [[UITextField alloc] initWithFrame:CGRectMake(0, 0, 190, 30)];
            tf.text = [LGPrefs objectForKey:row.key];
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
    if (row.type == LGRowChoice) {
        [LGPrefs savePref:@(row.choice) forKey:row.key notify:YES];
        [self previewChanged];
        [tv reloadData];
    } else if (row.type == LGRowAction && row.action) {
        ((void (*)(id, SEL))[self methodForSelector:row.action])(self, row.action);
    }
}

- (LGRow *)rowForTag:(NSInteger)tag {
    return self.sections[tag / 1000].rows[tag % 1000];
}

#pragma mark Controles

- (void)switchChanged:(UISwitch *)sw {
    LGRow *row = [self rowForTag:sw.tag];
    [LGPrefs savePref:@(sw.on) forKey:row.key notify:YES];
    [self previewChanged];
}

- (void)sliderChanged:(UISlider *)sl {
    LGRow *row = [self rowForTag:sl.tag];
    CGFloat v = row.percent ? sl.value : roundf(sl.value);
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

- (BOOL)textFieldShouldReturn:(UITextField *)tf {
    [tf resignFirstResponder];
    return YES;
}

- (void)textFieldDidEndEditing:(UITextField *)tf {
    LGRow *row = [self rowForTag:tf.tag];
    [LGPrefs savePref:(tf.text ?: @"") forKey:row.key notify:YES];
}

#pragma mark Acciones

- (void)collectFrom:(UIViewController *)vc into:(NSMutableOrderedSet *)out {
    if (!vc || vc == self.navigationController) return;
    [out addObject:[@"VC: " stringByAppendingString:NSStringFromClass(vc.class)]];
    if (vc.isViewLoaded && vc.view.window) [self collectViews:vc.view owner:vc into:out];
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

- (void)collectViews:(UIView *)v owner:(UIViewController *)owner into:(NSMutableOrderedSet *)out {
    UIViewController *vc = LGViewControllerForView(v);
    if (vc && vc != owner && v == vc.view) return; // lo recorre su propio VC
    if ([v isKindOfClass:UITableView.class] || [v isKindOfClass:UICollectionView.class]) {
        CGFloat a = v.backgroundColor ? CGColorGetAlpha(v.backgroundColor.CGColor) : 0;
        [out addObject:[NSString stringWithFormat:@"  Lista: %@ (fondo %.2f)", NSStringFromClass(v.class), a]];
    } else if ([v isKindOfClass:UITableViewCell.class] || [v isKindOfClass:UICollectionViewCell.class]) {
        [out addObject:[@"    Celda: " stringByAppendingString:NSStringFromClass(v.class)]];
    }
    for (UIView *s in v.subviews) [self collectViews:s owner:owner into:out];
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
        [self.tableView reloadData];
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
