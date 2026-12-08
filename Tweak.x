// LiquidWA 2.0 — Liquid Glass para WhatsApp
// Por AZA
//
// No depende de clases internas de WhatsApp (cambian en cada versión):
// modifica los componentes de UIKit que usa la app — listas, celdas,
// burbujas del chat, barra de escribir, barras y buscador.

#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import "LGCore.h"
#import "LGSettingsViewController.h"

#define LGRetain OBJC_ASSOCIATION_RETAIN_NONATOMIC

static char kLGListStyledKey, kLGOrigBgKey, kLGOrigSepKey, kLGInsetKey, kLGTabGlassKey,
            kLGGestureKey, kLGSearchGlassKey, kLGSearchBarKey, kLGBarVerKey,
            kLGBubbleGlassKey, kLGBubbleViewKey, kLGOrigAlphaKey, kLGSetAlphaKey,
            kLGOrigBubbleBgKey, kLGSetBubbleBgKey, kLGComposerKey, kLGComposerTimeKey,
            kLGComposerGlassKey, kLGHiddenByUsKey, kLGGroupedGlassKey;

static BOOL sSettingsVisible;
static char kLGCardFlagKey;   // la celda es una tarjeta de LiquidWA: no dejar que WhatsApp la repinte
static void LGFloatingScrollActivity(void);

#pragma mark - Utilidades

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

static BOOL LGViewHasText(UIView *v, int depth) {
    for (UIView *s in v.subviews) {
        if ([s isKindOfClass:UILabel.class] || [s isKindOfClass:UITextView.class]) return YES;
        if (depth < 4 && LGViewHasText(s, depth + 1)) return YES;
    }
    return NO;
}


#pragma mark - Listas

static BOOL LGIsHorizontalCollection(UIScrollView *sv) {
    if (![sv isKindOfClass:UICollectionView.class]) return NO;
    UICollectionViewLayout *l = ((UICollectionView *)sv).collectionViewLayout;
    return [l isKindOfClass:UICollectionViewFlowLayout.class] &&
           ((UICollectionViewFlowLayout *)l).scrollDirection == UICollectionViewScrollDirectionHorizontal;
}

static BOOL LGIsVerticalList(UIScrollView *sv) {
    CGSize s = sv.bounds.size;
    if (s.width < 200 || s.height < 200) return NO;
    CGAffineTransform t = sv.transform;
    if (t.a < 0 || t.d < 0) return NO;
    return !LGIsHorizontalCollection(sv);
}

static BOOL LGListIsStyled(UIScrollView *sv) {
    return objc_getAssociatedObject(sv, &kLGListStyledKey) != nil;
}

static void LGStyleSeparators(UITableView *tv) {
    BOOL hide = LGB(LGK_ENABLED) && LGB(LGK_CARDS) && tv.style == UITableViewStylePlain;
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

#pragma mark - Barra de escribir del chat

static void LGUnstyleComposer(UIView *bar) {
    LGGlassView *g = objc_getAssociatedObject(bar, &kLGComposerGlassKey);
    if (!g) return;
    [g removeFromSuperview];
    objc_setAssociatedObject(bar, &kLGComposerGlassKey, nil, LGRetain);
    for (UIView *s in bar.subviews) {
        if (objc_getAssociatedObject(s, &kLGHiddenByUsKey)) {
            s.alpha = 1;
            objc_setAssociatedObject(s, &kLGHiddenByUsKey, nil, LGRetain);
        }
    }
}

static void LGStyleComposer(UIView *bar) {
    if (!(LGB(LGK_ENABLED) && LGB(LGK_CHAT_COMPOSER))) { LGUnstyleComposer(bar); return; }
    CGSize bs = bar.bounds.size;
    for (UIView *s in bar.subviews) {
        if (objc_getAssociatedObject(s, &kLGHiddenByUsKey) || [s isKindOfClass:LGGlassView.class]) continue;
        BOOL full = s.bounds.size.width >= bs.width - 2 && s.bounds.size.height >= bs.height * 0.6;
        if (!full) continue;
        BOOL isBg = [s isKindOfClass:UIVisualEffectView.class] ||
                    [NSStringFromClass(s.class) containsString:@"Background"] ||
                    (LGColorIsOpaque(s.backgroundColor) && s.subviews.count == 0);
        if (isBg) {
            s.alpha = 0;
            objc_setAssociatedObject(s, &kLGHiddenByUsKey, @YES, LGRetain);
        }
    }
    LGClearIfNeutral(bar);
    LGGlassView *g = objc_getAssociatedObject(bar, &kLGComposerGlassKey);
    if (!g) {
        g = [[LGGlassView alloc] initWithFrame:CGRectInset(bar.bounds, 8, 4)];
        g.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        objc_setAssociatedObject(bar, &kLGComposerGlassKey, g, LGRetain);
    }
    if (g.superview != bar) [bar insertSubview:g atIndex:0];
    g.fixedRadius = MIN(LGF(LGK_RADIUS), 26);
}

static BOOL LGIsMessageInput(UIView *v) {
    if ([v isKindOfClass:UISearchTextField.class]) return NO;
    if ([v isKindOfClass:UITextView.class]) return ((UITextView *)v).isEditable;
    return [v isKindOfClass:UITextField.class];
}

// Campo de texto editable en la parte baja de la pantalla (fuera de la lista)
static UIView *LGFindBottomInput(UIView *v, UIView *skip, CGSize win, int depth) {
    if (v == skip || v.hidden || v.alpha < 0.05 || depth > 40) return nil;   // SwiftUI anida muchas vistas
    if (LGIsMessageInput(v)) {
        CGRect f = [v convertRect:v.bounds toView:nil];
        if (CGRectGetMidY(f) > win.height * 0.55 && f.size.width >= win.width * 0.3) return v;
    }
    for (UIView *s in v.subviews) {
        UIView *r = LGFindBottomInput(s, skip, win, depth + 1);
        if (r) return r;
    }
    return nil;
}

// Devuelve el campo de escribir del chat al que pertenece la lista (o nil si no es un chat).
// Funciona aunque la barra esté separada en piezas (+, campo, cámara, micrófono) o
// viva en la ventana del teclado (inputAccessoryView).
static UIView *LGComposerForList(UIScrollView *list) {
    id owner = LGViewControllerForView(list) ?: list;
    LGWeakBox *box = objc_getAssociatedObject(owner, &kLGComposerKey);
    UIView *input = box.obj;
    if (input && input.window) return input;

    // Buscar como mucho dos veces por segundo (layoutSubviews se llama al hacer scroll)
    NSNumber *last = objc_getAssociatedObject(owner, &kLGComposerTimeKey);
    CFAbsoluteTime now = CFAbsoluteTimeGetCurrent();
    if (last && now - last.doubleValue < 0.5) return nil;
    objc_setAssociatedObject(owner, &kLGComposerTimeKey, @(now), LGRetain);

    CGSize win = list.window.bounds.size;
    UIView *found = LGFindBottomInput(list.window, list, win, 0);
    if (!found) {
        for (UIWindow *w in LGAllWindows()) {
            NSString *wn = NSStringFromClass(w.class);
            if (w == list.window || !([wn containsString:@"TextEffects"] || [wn containsString:@"Keyboard"])) continue;
            found = LGFindBottomInput(w, nil, win, 0);
            if (found) break;
        }
    }
    if (!found) return nil;
    if (!box) {
        box = [LGWeakBox new];
        objc_setAssociatedObject(owner, &kLGComposerKey, box, LGRetain);
    }
    box.obj = found;
    return found;
}

// Lista de mensajes = lista grande en una pantalla que tiene barra de escribir
static void LGFindBubbleIn(UIView *v, UIView *content, CGFloat cw, int depth, UIView **best, CGFloat *bestArea);
static char kLGChatCacheKey;

// Segunda pista: la mayoría de las celdas visibles tienen una burbuja pegada a un lado
static BOOL LGListLooksLikeChat(UIScrollView *sv) {
    NSArray<UIView *> *cells = [sv respondsToSelector:@selector(visibleCells)] ? [(id)sv visibleCells] : @[];
    NSUInteger total = 0, hits = 0;
    for (UIView *cell in cells) {
        if (total >= 14) break;
        UIView *content = [(id)cell contentView];
        CGFloat cw = content.bounds.size.width;
        if (cw < sv.bounds.size.width * 0.8) continue;   // solo celdas a lo ancho
        total++;
        UIView *b = nil; CGFloat area = 0;
        LGFindBubbleIn(content, content, cw, 0, &b, &area);
        if (!b) continue;
        CGRect f = [b convertRect:b.bounds toView:content];
        BOOL toSide = CGRectGetMinX(f) < cw * 0.12 || CGRectGetMaxX(f) > cw * 0.88;
        if (f.size.width <= cw * 0.88 && toSide) hits++;
    }
    return hits >= 3 && hits * 2 >= total;
}

static BOOL LGIsChatList(UIScrollView *sv) {
    if (!LGB(LGK_ENABLED) || !sv.window) return NO;
    CGSize s = sv.bounds.size;
    if (s.width < 250 || s.height < 250 || LGIsHorizontalCollection(sv)) return NO;
    if (LGIsExcluded(sv)) return NO;

    // Una vez reconocida como chat, se queda como chat
    NSArray *cache = objc_getAssociatedObject(sv, &kLGChatCacheKey);
    if ([cache.firstObject boolValue]) return YES;
    CFAbsoluteTime now = CFAbsoluteTimeGetCurrent();
    if (cache && now - [cache[1] doubleValue] < 0.5) return NO;

    BOOL chat = LGComposerForList(sv) != nil || LGListLooksLikeChat(sv);
    objc_setAssociatedObject(sv, &kLGChatCacheKey, @[@(chat), @(now)], LGRetain);
    if (chat) {
        // Si antes se pintó como lista normal, deshacerlo ya
        for (UIView *cell in [(id)sv visibleCells]) [cell setNeedsLayout];
    }
    return chat;
}

static void LGStyleChatChrome(UIScrollView *list) {
    UIView *input = LGComposerForList(list);
    if (!input) return;
    // La barra = el ancestro más ancho del campo (si es una barra completa)
    UIView *bar = nil;
    CGFloat W = input.window.bounds.size.width;
    UIView *v = input.superview;
    for (int i = 0; v && i < 6; i++, v = v.superview) {
        if ([v isKindOfClass:UIWindow.class] || [list isDescendantOfView:v]) break;
        if (v.bounds.size.width >= W * 0.9 && v.bounds.size.height <= 220) bar = v;
    }
    if (!bar) return;   // barra en piezas sueltas: ya son cápsulas, se dejan como están
    NSNumber *ver = objc_getAssociatedObject(bar, &kLGBarVerKey);
    if (ver.unsignedIntegerValue == LGPrefs.version) return;
    objc_setAssociatedObject(bar, &kLGBarVerKey, @(LGPrefs.version), LGRetain);
    LGStyleComposer(bar);
}

static void LGHideSeparatorViews(UIView *v) {
    for (UIView *s in v.subviews) {
        if (!s.hidden && [NSStringFromClass(s.class) rangeOfString:@"Separator"].location != NSNotFound) s.hidden = YES;
    }
}

static void LGStyleList(UIScrollView *sv) {
    BOOL chat = LGIsChatList(sv);
    BOOL want = LGB(LGK_ENABLED) && LGB(LGK_GRADIENT) && (!chat || LGB(LGK_CHAT_BG));
    BOOL styled = LGListIsStyled(sv);

    if (!want && styled) {
        objc_setAssociatedObject(sv, &kLGListStyledKey, nil, LGRetain);
        if ([[(id)sv backgroundView] isKindOfClass:LGBackdropView.class]) [(id)sv setBackgroundView:nil];
        sv.backgroundColor = objc_getAssociatedObject(sv, &kLGOrigBgKey);
        styled = NO;
    } else if (want && !styled && sv.window && [(id)sv backgroundView] == nil && !LGIsExcluded(sv)) {
        // Listas a pantalla completa, opacas o transparentes (p. ej. Novedades)
        BOOL fullWidth = sv.bounds.size.width >= sv.window.bounds.size.width * 0.9;
        BOOL eligible = chat || (fullWidth && LGIsVerticalList(sv));
        if (eligible) {
            objc_setAssociatedObject(sv, &kLGOrigBgKey, sv.backgroundColor ?: UIColor.clearColor, LGRetain);
            objc_setAssociatedObject(sv, &kLGListStyledKey, @YES, LGRetain);
            sv.backgroundColor = UIColor.clearColor;
            [(id)sv setBackgroundView:[[LGBackdropView alloc] initWithFrame:sv.bounds]];
            styled = YES;
        }
    }

    if ([sv isKindOfClass:UITableView.class]) LGStyleSeparators((UITableView *)sv);
    if (styled && !chat && LGB(LGK_CARDS) && [sv isKindOfClass:UICollectionView.class]) LGHideSeparatorViews(sv);
    if (chat) LGStyleChatChrome(sv);
    if (sv.isDragging || sv.isDecelerating) LGFloatingScrollActivity();
}

static UIColor *LGFilterListBackground(UIScrollView *sv, UIColor *c) {
    if (LGListIsStyled(sv) && c && CGColorGetAlpha(c.CGColor) > 0.01) {
        objc_setAssociatedObject(sv, &kLGOrigBgKey, c, LGRetain);
        return UIColor.clearColor;
    }
    return c;
}

#pragma mark - Burbujas del chat

static char kLGFadeViewKey, kLGFadeShapeKey, kLGOrigFillKey, kLGSetFillKey;

static BOOL LGIsStretchable(UIImage *im) {
    return im && !UIEdgeInsetsEqualToEdgeInsets(im.capInsets, UIEdgeInsetsZero);
}

// Capa con relleno que dibuja la burbuja (si WhatsApp la dibuja con un trazado)
static CAShapeLayer *LGFillShapeIn(CALayer *layer, CGSize size) {
    for (CALayer *l in layer.sublayers) {
        if (![l isKindOfClass:CAShapeLayer.class]) continue;
        CAShapeLayer *sl = (CAShapeLayer *)l;
        if (sl.path && sl.fillColor && CGColorGetAlpha(sl.fillColor) > 0.01 &&
            CGPathGetBoundingBox(sl.path).size.width >= size.width * 0.8 &&
            CGPathGetBoundingBox(sl.path).size.height >= size.height * 0.8) return sl;
    }
    return nil;
}

static void LGFindBubbleIn(UIView *v, UIView *content, CGFloat cw, int depth, UIView **best, CGFloat *bestArea) {
    for (UIView *s in v.subviews) {
        if (s.hidden || [s isKindOfClass:LGGlassView.class]) continue;
        CGRect f = [s convertRect:s.bounds toView:content];
        if (f.size.width >= 36 && f.size.width <= cw * 0.93 && f.size.height >= 24) {
            BOOL cand = NO;
            NSString *cn = NSStringFromClass(s.class);
            if ([cn rangeOfString:@"Bubble" options:NSCaseInsensitiveSearch].location != NSNotFound) {
                cand = YES;
            } else if ([s isKindOfClass:UIImageView.class]) {
                cand = LGIsStretchable(((UIImageView *)s).image);   // imagen estirable = fondo de burbuja
            } else if (LGFillShapeIn(s.layer, s.bounds.size)) {
                cand = YES;
            } else if (s.layer.cornerRadius >= 6 && s.backgroundColor && CGColorGetAlpha(s.backgroundColor.CGColor) > 0.5) {
                cand = YES;
            }
            CGFloat area = f.size.width * f.size.height;
            if (cand && area > *bestArea) { *best = s; *bestArea = area; }
        }
        if (depth < 5) LGFindBubbleIn(s, content, cw, depth + 1, best, bestArea);
    }
}

#pragma mark Atenuar el color original (sin tocar el texto)

static void LGRestoreFadeView(UIView *v) {
    if (!v) return;
    NSNumber *a = objc_getAssociatedObject(v, &kLGOrigAlphaKey);
    if (a) v.alpha = a.doubleValue;
    UIColor *bg = objc_getAssociatedObject(v, &kLGOrigBubbleBgKey);
    if (bg) v.backgroundColor = bg;
    objc_setAssociatedObject(v, &kLGOrigAlphaKey, nil, LGRetain);
    objc_setAssociatedObject(v, &kLGSetAlphaKey, nil, LGRetain);
    objc_setAssociatedObject(v, &kLGOrigBubbleBgKey, nil, LGRetain);
    objc_setAssociatedObject(v, &kLGSetBubbleBgKey, nil, LGRetain);
}

static void LGRestoreFadeShape(CAShapeLayer *l) {
    if (!l) return;
    id orig = objc_getAssociatedObject(l, &kLGOrigFillKey);
    if (orig) l.fillColor = (__bridge CGColorRef)orig;
    objc_setAssociatedObject(l, &kLGOrigFillKey, nil, LGRetain);
    objc_setAssociatedObject(l, &kLGSetFillKey, nil, LGRetain);
}

static void LGFadeView(UIView *v, CGFloat keep) {
    if ([v isKindOfClass:UIImageView.class] && !LGViewHasText(v, 0)) {
        NSNumber *set = objc_getAssociatedObject(v, &kLGSetAlphaKey);
        NSNumber *orig = objc_getAssociatedObject(v, &kLGOrigAlphaKey);
        if (!orig || !set || fabs(set.doubleValue - v.alpha) > 0.01) {
            orig = @(v.alpha);   // WhatsApp lo cambió: nuevo valor original
            objc_setAssociatedObject(v, &kLGOrigAlphaKey, orig, LGRetain);
        }
        CGFloat target = orig.doubleValue * keep;
        if (fabs(v.alpha - target) > 0.01) v.alpha = target;
        objc_setAssociatedObject(v, &kLGSetAlphaKey, @(v.alpha), LGRetain);
    } else if (v.backgroundColor && CGColorGetAlpha(v.backgroundColor.CGColor) > 0.01) {
        UIColor *set = objc_getAssociatedObject(v, &kLGSetBubbleBgKey);
        UIColor *orig = objc_getAssociatedObject(v, &kLGOrigBubbleBgKey);
        if (!orig || !set || ![set isEqual:v.backgroundColor]) {
            orig = v.backgroundColor;
            objc_setAssociatedObject(v, &kLGOrigBubbleBgKey, orig, LGRetain);
        }
        v.backgroundColor = [orig colorWithAlphaComponent:CGColorGetAlpha(orig.CGColor) * keep];
        objc_setAssociatedObject(v, &kLGSetBubbleBgKey, v.backgroundColor, LGRetain);
    }
}

static void LGFadeShape(CAShapeLayer *l, CGFloat keep) {
    id set = objc_getAssociatedObject(l, &kLGSetFillKey);
    id orig = objc_getAssociatedObject(l, &kLGOrigFillKey);
    if (!orig || !set || !CGColorEqualToColor((__bridge CGColorRef)set, l.fillColor)) {
        orig = (__bridge id)l.fillColor;
        objc_setAssociatedObject(l, &kLGOrigFillKey, orig, LGRetain);
    }
    CGColorRef o = (__bridge CGColorRef)orig;
    CGColorRef c = CGColorCreateCopyWithAlpha(o, CGColorGetAlpha(o) * keep);
    l.fillColor = c;
    objc_setAssociatedObject(l, &kLGSetFillKey, (__bridge id)c, LGRetain);
    CGColorRelease(c);
}

#pragma mark Colita de WhatsApp

static char kLGTailsKey, kLGTailOrigKey;

// Oculta (o restaura) las piezas sueltas de la colita que dibuja WhatsApp
static void LGRestoreTails(UIView *cell) {
    NSArray<LGWeakBox *> *list = objc_getAssociatedObject(cell, &kLGTailsKey);
    for (LGWeakBox *b in list) {
        id o = b.obj;
        NSNumber *orig = o ? objc_getAssociatedObject(o, &kLGTailOrigKey) : nil;
        if (!orig) continue;
        if ([o isKindOfClass:UIView.class]) ((UIView *)o).alpha = orig.doubleValue;
        else ((CALayer *)o).opacity = orig.floatValue;
        objc_setAssociatedObject(o, &kLGTailOrigKey, nil, LGRetain);
    }
    objc_setAssociatedObject(cell, &kLGTailsKey, nil, LGRetain);
}

static void LGRememberTail(UIView *cell, id obj, CGFloat current) {
    if (!objc_getAssociatedObject(obj, &kLGTailOrigKey))
        objc_setAssociatedObject(obj, &kLGTailOrigKey, @(current), LGRetain);
    NSMutableArray *list = objc_getAssociatedObject(cell, &kLGTailsKey);
    if (!list) {
        list = [NSMutableArray array];
        objc_setAssociatedObject(cell, &kLGTailsKey, list, LGRetain);
    }
    for (LGWeakBox *b in list) if (b.obj == obj) return;
    LGWeakBox *b = [LGWeakBox new];
    b.obj = obj;
    [list addObject:b];
}

// ¿Este rectángulo está pegado a una esquina inferior de la burbuja?
static BOOL LGIsTailRect(CGRect f, CGRect bf) {
    if (f.size.width < 3 || f.size.width > 28 || f.size.height < 3 || f.size.height > 32) return NO;
    if (fabs(CGRectGetMaxY(f) - CGRectGetMaxY(bf)) > 12) return NO;
    // La colita siempre sobresale del borde (así no se confunde con la hora o los ✓✓)
    BOOL left = CGRectGetMinX(f) < CGRectGetMinX(bf) - 1 && CGRectGetMaxX(f) > CGRectGetMinX(bf) - 22;
    BOOL right = CGRectGetMaxX(f) > CGRectGetMaxX(bf) + 1 && CGRectGetMinX(f) < CGRectGetMaxX(bf) + 22;
    return left || right;
}

@interface LGTailPiece : NSObject
@property (nonatomic, strong) id obj;          // UIView o CALayer
@property (nonatomic) CGRect rect;             // donde se dibuja (coordenadas del padre de la burbuja)
@end
@implementation LGTailPiece
@end

// Busca la colita (vistas o capas pequeñas que sobresalen de una esquina inferior).
// Si hide = YES, la oculta. Devuelve las piezas encontradas.
static NSArray<LGTailPiece *> *LGFindTails(UIView *cell, UIView *bubble, UIView *glass, BOOL hide) {
    NSMutableArray<LGTailPiece *> *out = [NSMutableArray array];
    UIView *parent = bubble.superview;
    CGRect bf = bubble.frame;
    NSMutableArray<UIView *> *views = [NSMutableArray arrayWithArray:parent.subviews];
    [views addObjectsFromArray:bubble.subviews];
    for (UIView *v in views) {
        if (v == bubble || v == glass || [v isKindOfClass:LGGlassView.class] || [v isKindOfClass:UILabel.class]) continue;
        if (v.hidden || LGViewHasText(v, 0)) continue;
        CGRect f = v.superview == parent ? v.frame : [bubble convertRect:v.frame toView:parent];
        if (!LGIsTailRect(f, bf)) continue;
        LGTailPiece *p = [LGTailPiece new];
        p.obj = v;
        p.rect = f;
        [out addObject:p];
        if (hide && v.alpha > 0.01) {
            LGRememberTail(cell, v, v.alpha);
            v.alpha = 0;
        }
    }
    // Capas dibujadas a mano que se salen por la esquina
    for (CALayer *l in [bubble.layer.sublayers copy] ?: @[]) {
        if (l.hidden || l == glass.layer) continue;
        BOOL isViewLayer = NO;
        for (UIView *v in bubble.subviews) if (v.layer == l) { isViewLayer = YES; break; }
        if (isViewLayer) continue;   // ya revisada como vista
        CGRect f = [bubble.layer convertRect:l.bounds fromLayer:l];
        if ([l isKindOfClass:CAShapeLayer.class] && ((CAShapeLayer *)l).path) {
            f = [bubble.layer convertRect:CGPathGetBoundingBox(((CAShapeLayer *)l).path) fromLayer:l];
        }
        f = [bubble convertRect:f toView:parent];
        if (!LGIsTailRect(f, bf)) continue;
        LGTailPiece *p = [LGTailPiece new];
        p.obj = l;
        p.rect = [bubble convertRect:[bubble.layer convertRect:l.bounds fromLayer:l] toView:parent];
        [out addObject:p];
        if (hide && l.opacity > 0.01) {
            LGRememberTail(cell, l, l.opacity);
            l.opacity = 0;
        }
    }
    return out;
}

#pragma mark Silueta idéntica a la de WhatsApp

static UIRectCorner LGRectCorners(CACornerMask m) {
    UIRectCorner c = 0;
    if (m & kCALayerMinXMinYCorner) c |= UIRectCornerTopLeft;
    if (m & kCALayerMaxXMinYCorner) c |= UIRectCornerTopRight;
    if (m & kCALayerMinXMaxYCorner) c |= UIRectCornerBottomLeft;
    if (m & kCALayerMaxXMaxYCorner) c |= UIRectCornerBottomRight;
    return c;
}

static UIBezierPath *LGRoundedPath(CGRect r, CGFloat radius, CACornerMask m) {
    UIRectCorner rc = LGRectCorners(m);
    if (rc == UIRectCornerAllCorners || rc == 0) return [UIBezierPath bezierPathWithRoundedRect:r cornerRadius:radius];
    return [UIBezierPath bezierPathWithRoundedRect:r byRoundingCorners:rc cornerRadii:CGSizeMake(radius, radius)];
}

// Redondeo real de la burbuja de WhatsApp (y qué esquinas lo llevan)
static CGFloat LGWhatsAppRadius(UIView *bubble, UIView *fadeView, CACornerMask *mask) {
    NSMutableArray<UIView *> *cands = [NSMutableArray array];
    if (fadeView) [cands addObject:fadeView];
    [cands addObject:bubble];
    CGSize bs = bubble.bounds.size;
    for (UIView *s in bubble.subviews) {
        if (s.bounds.size.width >= bs.width * 0.9 && s.bounds.size.height >= bs.height * 0.9) [cands addObject:s];
    }
    for (UIView *v in cands) {
        if (v.layer.cornerRadius > 0.5) {
            *mask = v.layer.maskedCorners;
            return v.layer.cornerRadius;
        }
    }
    *mask = kCALayerMinXMinYCorner | kCALayerMaxXMinYCorner | kCALayerMinXMaxYCorner | kCALayerMaxXMaxYCorner;
    return MAX(LGF(LGK_BUBBLE_RADIUS), 1);
}

// Dibuja la silueta exacta: el rectángulo redondeado de WhatsApp + su colita real
static UIImage *LGSilhouette(CGRect unionR, CGRect bubbleR, CGFloat radius, CACornerMask cm, NSArray<LGTailPiece *> *tails) {
    static NSCache *cache;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ cache = [NSCache new]; cache.countLimit = 120; });

    NSMutableString *key = [NSMutableString stringWithFormat:@"%.1f,%.1f|%.1f,%.1f,%.1f,%.1f|%.1f|%lu",
        unionR.size.width, unionR.size.height, bubbleR.origin.x - unionR.origin.x, bubbleR.origin.y - unionR.origin.y,
        bubbleR.size.width, bubbleR.size.height, radius, (unsigned long)cm];
    for (LGTailPiece *t in tails) {
        [key appendFormat:@"|%@:%.1f,%.1f,%.1f,%.1f", NSStringFromClass([t.obj class]),
            t.rect.origin.x - unionR.origin.x, t.rect.origin.y - unionR.origin.y, t.rect.size.width, t.rect.size.height];
    }
    UIImage *img = [cache objectForKey:key];
    if (img) return img;

    UIGraphicsImageRendererFormat *fmt = [UIGraphicsImageRendererFormat preferredFormat];
    fmt.opaque = NO;
    UIGraphicsImageRenderer *r = [[UIGraphicsImageRenderer alloc] initWithSize:unionR.size format:fmt];
    img = [r imageWithActions:^(UIGraphicsImageRendererContext *ctx) {
        CGContextRef c = ctx.CGContext;
        CGRect br = CGRectOffset(bubbleR, -unionR.origin.x, -unionR.origin.y);
        [UIColor.blackColor setFill];
        [LGRoundedPath(br, radius, cm) fill];

        [CATransaction begin];
        [CATransaction setDisableActions:YES];
        for (LGTailPiece *t in tails) {
            CALayer *l = [t.obj isKindOfClass:UIView.class] ? ((UIView *)t.obj).layer : (CALayer *)t.obj;
            float saved = l.opacity;
            NSNumber *orig = objc_getAssociatedObject(t.obj, &kLGTailOrigKey);
            l.opacity = orig ? orig.floatValue : 1;
            CGContextSaveGState(c);
            CGContextTranslateCTM(c, t.rect.origin.x - unionR.origin.x - l.bounds.origin.x,
                                     t.rect.origin.y - unionR.origin.y - l.bounds.origin.y);
            [l renderInContext:c];
            CGContextRestoreGState(c);
            l.opacity = saved;
        }
        [CATransaction commit];
    }];
    [cache setObject:img forKey:key];
    return img;
}

#pragma mark Quitar todos los rellenos de color de la burbuja

static char kLGExtraFadesKey, kLGOrigLayerBgKey, kLGSetLayerBgKey;

static void LGTrackFade(UIView *cell, id obj) {
    NSMutableArray *list = objc_getAssociatedObject(cell, &kLGExtraFadesKey);
    if (!list) {
        list = [NSMutableArray array];
        objc_setAssociatedObject(cell, &kLGExtraFadesKey, list, LGRetain);
    }
    for (LGWeakBox *b in list) if (b.obj == obj) return;
    LGWeakBox *b = [LGWeakBox new];
    b.obj = obj;
    [list addObject:b];
}

static void LGFadeLayerBg(UIView *cell, CALayer *l, CGFloat keep) {
    id set = objc_getAssociatedObject(l, &kLGSetLayerBgKey);
    id orig = objc_getAssociatedObject(l, &kLGOrigLayerBgKey);
    if (!orig || !set || !CGColorEqualToColor((__bridge CGColorRef)set, l.backgroundColor)) {
        orig = (__bridge id)l.backgroundColor;
        objc_setAssociatedObject(l, &kLGOrigLayerBgKey, orig, LGRetain);
    }
    CGColorRef o = (__bridge CGColorRef)orig;
    CGColorRef c = CGColorCreateCopyWithAlpha(o, CGColorGetAlpha(o) * keep);
    l.backgroundColor = c;
    objc_setAssociatedObject(l, &kLGSetLayerBgKey, (__bridge id)c, LGRetain);
    CGColorRelease(c);
    LGTrackFade(cell, l);
}

static void LGRestoreExtraFades(UIView *cell) {
    for (LGWeakBox *b in objc_getAssociatedObject(cell, &kLGExtraFadesKey)) {
        id o = b.obj;
        if (!o) continue;
        if ([o isKindOfClass:UIView.class]) {
            LGRestoreFadeView(o);
        } else if ([o isKindOfClass:CAShapeLayer.class] && objc_getAssociatedObject(o, &kLGOrigFillKey)) {
            LGRestoreFadeShape(o);
        }
        if ([o isKindOfClass:CALayer.class]) {
            id orig = objc_getAssociatedObject(o, &kLGOrigLayerBgKey);
            if (orig) ((CALayer *)o).backgroundColor = (__bridge CGColorRef)orig;
            objc_setAssociatedObject(o, &kLGOrigLayerBgKey, nil, LGRetain);
            objc_setAssociatedObject(o, &kLGSetLayerBgKey, nil, LGRetain);
        }
    }
    objc_setAssociatedObject(cell, &kLGExtraFadesKey, nil, LGRetain);
}

// Revisa la burbuja y sus piezas grandes: color de vista, color de capa, imagen o trazado
static void LGFadeAllFills(UIView *cell, UIView *v, UIView *bubble, CGFloat keep, int depth) {
    CGSize bs = bubble.bounds.size;
    BOOL big = v == bubble || (v.bounds.size.width >= bs.width * 0.85 && v.bounds.size.height >= bs.height * 0.85);
    if (big && ![v isKindOfClass:LGGlassView.class] && ![v isKindOfClass:UILabel.class] && ![v isKindOfClass:UITextView.class]) {
        UIColor *bg = v.backgroundColor;
        if ([v isKindOfClass:UIImageView.class] && !LGViewHasText(v, 0) &&
            (LGIsStretchable(((UIImageView *)v).image) || !((UIImageView *)v).image)) {
            LGFadeView(v, keep); LGTrackFade(cell, v);
        } else if (bg && CGColorGetAlpha(bg.CGColor) > 0.01 && ![bg isEqual:UIColor.clearColor]) {
            LGFadeView(v, keep); LGTrackFade(cell, v);
        } else if (v.layer.backgroundColor && CGColorGetAlpha(v.layer.backgroundColor) > 0.01) {
            LGFadeLayerBg(cell, v.layer, keep);
        }
        for (CALayer *l in [v.layer.sublayers copy] ?: @[]) {
            BOOL viewLayer = NO;
            for (UIView *sv in v.subviews) if (sv.layer == l) { viewLayer = YES; break; }
            if (viewLayer) continue;
            if (l.bounds.size.width < bs.width * 0.85 || l.bounds.size.height < bs.height * 0.85) continue;
            if ([l isKindOfClass:CAShapeLayer.class] && ((CAShapeLayer *)l).fillColor &&
                CGColorGetAlpha(((CAShapeLayer *)l).fillColor) > 0.01) {
                LGFadeShape((CAShapeLayer *)l, keep); LGTrackFade(cell, l);
            } else if (l.backgroundColor && CGColorGetAlpha(l.backgroundColor) > 0.01) {
                LGFadeLayerBg(cell, l, keep);
            }
        }
    }
    if (depth < 2) for (UIView *s in v.subviews) LGFadeAllFills(cell, s, bubble, keep, depth + 1);
}

#pragma mark Celda del chat

static void LGClearBubbleCell(UIView *cell) {
    LGGlassView *g = objc_getAssociatedObject(cell, &kLGBubbleGlassKey);
    if (g) {
        [g removeFromSuperview];
        objc_setAssociatedObject(cell, &kLGBubbleGlassKey, nil, LGRetain);
    }
    LGWeakBox *fv = objc_getAssociatedObject(cell, &kLGFadeViewKey);
    LGRestoreFadeView(fv.obj); fv.obj = nil;
    LGWeakBox *fs = objc_getAssociatedObject(cell, &kLGFadeShapeKey);
    LGRestoreFadeShape(fs.obj); fs.obj = nil;
    LGRestoreTails(cell);
    LGRestoreExtraFades(cell);
    LGWeakBox *box = objc_getAssociatedObject(cell, &kLGBubbleViewKey);
    box.obj = nil;
    UIView *content = [(id)cell contentView];
    if (!CATransform3DIsIdentity(content.layer.sublayerTransform)) content.layer.sublayerTransform = CATransform3DIdentity;
}

static LGWeakBox *LGBox(id owner, const void *key) {
    LGWeakBox *b = objc_getAssociatedObject(owner, key);
    if (!b) {
        b = [LGWeakBox new];
        objc_setAssociatedObject(owner, key, b, LGRetain);
    }
    return b;
}

static void LGStyleBubbleCell(UIView *cell) {
    if (!LGB(LGK_CHAT_BUBBLES)) { LGClearBubbleCell(cell); return; }
    UIView *content = [(id)cell contentView];
    CGFloat cw = content.bounds.size.width;
    BOOL replace = LGB(LGK_REPLACE_BUBBLES);

    LGWeakBox *box = LGBox(cell, &kLGBubbleViewKey);
    UIView *bubble = box.obj;
    if (bubble && (![bubble isDescendantOfView:content] || bubble.hidden ||
                   bubble.bounds.size.width > cw * 0.93 || bubble.bounds.size.height < 24)) {
        LGClearBubbleCell(cell);
        bubble = nil;
    }
    if (!bubble) {
        CGFloat area = 0;
        LGFindBubbleIn(content, content, cw, 0, &bubble, &area);
    }
    if (!bubble) { LGClearBubbleCell(cell); return; }
    box.obj = bubble;

    CGRect bfc = [bubble convertRect:bubble.bounds toView:content];
    BOOL mine = CGRectGetMidX(bfc) > cw / 2;

    // ---- Forma de la burbuja ----
    UIView *shapeView = bubble;
    UIImage *maskImage = nil;
    UIBezierPath *maskPath = nil;
    CAShapeLayer *fillShape = nil;
    UIView *fadeView = nil;

    if ([bubble isKindOfClass:UIImageView.class] && LGIsStretchable(((UIImageView *)bubble).image)) {
        maskImage = ((UIImageView *)bubble).image;
        fadeView = bubble;
    } else {
        CGSize bs = bubble.bounds.size;
        for (UIView *s in bubble.subviews) {
            if ([s isKindOfClass:UIImageView.class] && LGIsStretchable(((UIImageView *)s).image) &&
                s.bounds.size.width >= bs.width * 0.85 && s.bounds.size.height >= bs.height * 0.85) {
                shapeView = s;
                maskImage = ((UIImageView *)s).image;
                fadeView = s;
                break;
            }
        }
        if (!maskImage) {
            fillShape = LGFillShapeIn(bubble.layer, bs);
            CAShapeLayer *src = fillShape;
            if (!src && [bubble.layer.mask isKindOfClass:CAShapeLayer.class] && ((CAShapeLayer *)bubble.layer.mask).path)
                src = (CAShapeLayer *)bubble.layer.mask;
            if (src) {
                maskPath = [UIBezierPath bezierPathWithCGPath:src.path];
                [maskPath applyTransform:CGAffineTransformMakeTranslation(src.frame.origin.x, src.frame.origin.y)];
            }
            if (!fillShape) fadeView = bubble;
        }
    }

    LGGlassView *g = objc_getAssociatedObject(cell, &kLGBubbleGlassKey);
    if (!g) {
        g = [LGGlassView new];
        objc_setAssociatedObject(cell, &kLGBubbleGlassKey, g, LGRetain);
    }

    // ---- Colita y forma ----
    NSArray<LGTailPiece *> *tails = @[];
    if (!maskImage) {
        tails = LGFindTails(cell, bubble, g, replace);
        if (!replace) LGRestoreTails(cell);
    }
    CGRect frame = shapeView.frame;
    BOOL identical = LGB(LGK_BUBBLE_TAIL);
    CGAffineTransform maskTr = CGAffineTransformIdentity;
    if (replace && !maskImage && !maskPath) {
        if (identical) {
            // Idéntica a WhatsApp: su redondeo, sus esquinas y su colita real, pero en vidrio
            CACornerMask cm;
            CGFloat radius = LGWhatsAppRadius(bubble, fadeView, &cm);
            CGRect bubbleR = shapeView.frame;
            CGRect unionR = bubbleR;
            for (LGTailPiece *t in tails) unionR = CGRectUnion(unionR, t.rect);
            frame = CGRectIntegral(unionR);
            if (tails.count) {
                maskImage = LGSilhouette(frame, bubbleR, radius, cm, tails);
            } else {
                maskPath = LGRoundedPath(CGRectOffset(bubbleR, -frame.origin.x, -frame.origin.y), radius, cm);
            }
        } else if (tails.count) {
            // Estilo LiquidWA: redondeo propio y colita de vidrio propia
            CGFloat radius = MAX(LGF(LGK_BUBBLE_RADIUS), 1);
            UIEdgeInsets grow = mine ? UIEdgeInsetsMake(0, 0, 2, 8) : UIEdgeInsetsMake(0, 8, 2, 0);
            frame = CGRectMake(frame.origin.x - grow.left, frame.origin.y, frame.size.width + grow.left + grow.right, frame.size.height + grow.bottom);
            CGRect r = CGRectMake(grow.left, 0, shapeView.bounds.size.width, shapeView.bounds.size.height);
            maskPath = LGBubblePathWithTail(r, radius, mine);
        }
    } else if (maskImage) {
        CGAffineTransform st = shapeView.transform;
        maskTr = CGAffineTransformMakeScale(st.a < 0 ? -1 : 1, st.d < 0 ? -1 : 1);
    }

    // ---- Vidrio detrás ----
    UIView *parent = shapeView.superview;
    if (g.superview != parent ||
        [parent.subviews indexOfObject:g] > [parent.subviews indexOfObject:shapeView]) {
        [parent insertSubview:g belowSubview:shapeView];
    }
    g.frame = frame;
    g.maskTransform = maskTr;
    g.maskImage = maskImage;
    g.maskPath = maskPath;
    g.fixedRadius = MAX(LGF(LGK_BUBBLE_RADIUS), 1);
    g.tintOverride = LGC(mine ? LGK_MY_BUBBLE : LGK_OTHER_BUBBLE);
    g.gradientTint = mine && LGB(LGK_BUBBLE_GRADIENT);

    // ---- Color de WhatsApp: reemplazado (0) o atenuado ----
    CGFloat keep = replace ? 0 : LGF(LGK_BUBBLE_KEEP);
    LGWeakBox *fv = LGBox(cell, &kLGFadeViewKey);
    if (fv.obj && fv.obj != fadeView) LGRestoreFadeView(fv.obj);
    fv.obj = fadeView;
    if (fadeView) LGFadeView(fadeView, keep);
    LGWeakBox *fs = LGBox(cell, &kLGFadeShapeKey);
    if (fs.obj && fs.obj != fillShape) LGRestoreFadeShape(fs.obj);
    fs.obj = fillShape;
    if (fillShape) LGFadeShape(fillShape, keep);
    if (replace) LGFadeAllFills(cell, bubble, bubble, 0, 0);   // fuera todo el color de WhatsApp
    else LGRestoreExtraFades(cell);

    // ---- Tamaño (anclado a su lado para no salirse de la pantalla) ----
    CGFloat s = LGF(LGK_BUBBLE_SCALE);
    CATransform3D tr = CATransform3DIdentity;
    if (fabs(s - 1) > 0.005) {
        CGFloat tx = (mine ? 1 : -1) * (cw / 2) * (1 - s);
        tr = CATransform3DMakeAffineTransform(CGAffineTransformMake(s, 0, 0, s, tx, 0));
    }
    if (!CATransform3DEqualToTransform(content.layer.sublayerTransform, tr)) content.layer.sublayerTransform = tr;
}

#pragma mark - Chats no leídos

static UIColor *LGViewFill(UIView *v) {
    if (v.backgroundColor && CGColorGetAlpha(v.backgroundColor.CGColor) > 0.5) return v.backgroundColor;
    if (v.layer.backgroundColor && CGColorGetAlpha(v.layer.backgroundColor) > 0.5) return [UIColor colorWithCGColor:v.layer.backgroundColor];
    return nil;
}

// Insignia redonda con un número (1, 2, 99…) y color vivo = chat con mensajes sin leer
static BOOL LGHasUnreadBadge(UIView *v, int depth) {
    static NSCharacterSet *notDigits;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ notDigits = NSCharacterSet.decimalDigitCharacterSet.invertedSet; });
    for (UIView *s in v.subviews) {
        if (s.hidden || s.alpha < 0.05) continue;
        if ([s isKindOfClass:UILabel.class]) {
            NSString *t = ((UILabel *)s).text;
            if (t.length && t.length <= 3 && [t rangeOfCharacterFromSet:notDigits].location == NSNotFound) {
                for (UIView *bg in @[s, s.superview ?: s]) {
                    UIColor *fill = LGViewFill(bg);
                    if (fill && !LGColorIsNeutral(fill) && bg.bounds.size.width <= 40 && bg.bounds.size.height <= 30) return YES;
                }
            }
        }
        if (depth < 5 && LGHasUnreadBadge(s, depth + 1)) return YES;
    }
    return NO;
}

#pragma mark - Celdas (tarjetas, cápsulas y ajustes)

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
            return (LGListIsStyled(list) && LGB(LGK_GROUPED)) ? LGCellGrouped : LGCellNone;
        if (LGB(LGK_CARDS) && opaqueList && LGIsVerticalList(list) &&
            cs.height >= 40 && cs.height <= 160 && cs.width >= ls.width * 0.85) return LGCellCard;
        return LGCellNone;
    }

    if (LGB(LGK_CHIPS) && ls.height <= 90 && cs.height >= 22 && cs.height <= 52 &&
        cs.width <= 240 && ls.width > cs.width * 1.5) return LGCellChip;

    if (LGB(LGK_CARDS) && opaqueList && LGIsVerticalList(list) &&
        cs.height >= 44 && cs.height <= 160 && cs.width >= ls.width * 0.85) return LGCellCard;
    return LGCellNone;
}

static CACornerMask LGGroupedCorners(UIView *cell) {
    UITableView *tv = (UITableView *)LGListForCell(cell);
    if (![tv isKindOfClass:UITableView.class]) return 0;
    NSIndexPath *ip = [tv indexPathForCell:(UITableViewCell *)cell];
    if (!ip) return 0;
    NSInteger rows = [tv numberOfRowsInSection:ip.section];
    CACornerMask m = 0;
    if (ip.row == 0) m |= kCALayerMinXMinYCorner | kCALayerMaxXMinYCorner;
    if (ip.row == rows - 1) m |= kCALayerMinXMaxYCorner | kCALayerMaxXMaxYCorner;
    return m;
}

static void LGUnstyleGroupedCell(UIView *cellView) {
    id cell = cellView;
    if (!objc_getAssociatedObject(cell, &kLGGroupedGlassKey)) return;
    objc_setAssociatedObject(cell, &kLGGroupedGlassKey, nil, LGRetain);
    if ([cell respondsToSelector:@selector(backgroundConfiguration)] && [cell backgroundConfiguration] &&
        [[cell backgroundConfiguration].customView isKindOfClass:LGGlassView.class]) {
        UIBackgroundConfiguration *bc = [[cell backgroundConfiguration] copy];
        bc.customView = nil;
        bc.backgroundColor = nil;
        [cell setBackgroundConfiguration:bc];
    }
    if ([[cell backgroundView] isKindOfClass:LGGlassView.class]) [cell setBackgroundView:nil];
}

static void LGStyleGroupedCell(UIView *cellView) {
    id cell = cellView;
    LGGlassView *g = objc_getAssociatedObject(cell, &kLGGroupedGlassKey);
    if (!g) {
        g = [LGGlassView new];
        g.square = YES;
        objc_setAssociatedObject(cell, &kLGGroupedGlassKey, g, LGRetain);
    }
    CACornerMask m = LGGroupedCorners(cellView);
    g.square = (m == 0);
    if (m) g.cornerMask = m;

    if ([cell respondsToSelector:@selector(backgroundConfiguration)] && [cell backgroundConfiguration]) {
        UIBackgroundConfiguration *bc = [cell backgroundConfiguration];
        if (bc.customView != g) {
            bc = [bc copy];
            bc.customView = g;
            bc.backgroundColor = UIColor.clearColor;
            [cell setBackgroundConfiguration:bc];
        }
    } else if ([cell backgroundView] != g) {
        [cell setBackgroundView:g];
        cellView.backgroundColor = UIColor.clearColor;
    }
}

static void LGStyleCell(UIView *cellView) {
    id cell = cellView;
    UIScrollView *list = LGListForCell(cellView);

    // Celdas del chat → burbujas de vidrio (y nada de tarjetas)
    if (list && LGIsChatList(list)) {
        objc_setAssociatedObject(cell, &kLGCardFlagKey, nil, LGRetain);
        if ([[cell backgroundView] isKindOfClass:LGCardBackgroundView.class]) {
            [cell setBackgroundView:nil];
            if ([[cell selectedBackgroundView] isKindOfClass:LGCardBackgroundView.class]) [cell setSelectedBackgroundView:nil];
            objc_setAssociatedObject(cell, &kLGInsetKey, nil, LGRetain);
            [cell setNeedsLayout];
        }
        LGStyleBubbleCell(cellView);
        return;
    }
    if (objc_getAssociatedObject(cell, &kLGBubbleGlassKey)) LGClearBubbleCell(cellView);

    BOOL ours = [[cell backgroundView] isKindOfClass:LGCardBackgroundView.class];
    LGCellKind kind = LGB(LGK_ENABLED) ? LGKindForCell(cellView, list) : LGCellNone;

    if (kind != LGCellGrouped) LGUnstyleGroupedCell(cellView);
    if (kind == LGCellNone || kind == LGCellGrouped) {
        objc_setAssociatedObject(cell, &kLGCardFlagKey, nil, LGRetain);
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
    objc_setAssociatedObject(cell, &kLGCardFlagKey, chip ? nil : @YES, LGRetain);
    LGCardBackgroundView *cardBg = (LGCardBackgroundView *)[cell backgroundView];
    cardBg.capsule = chip;
    cardBg.glow = !chip && LGB(LGK_UNREAD_GLOW) && LGHasUnreadBadge([cell contentView], 0);
    id sel = [cell selectedBackgroundView];
    if ([sel isKindOfClass:LGCardBackgroundView.class]) ((LGCardBackgroundView *)sel).capsule = chip;

    LGClearIfNeutral(cellView);
    if (!chip) LGHideSeparatorViews(cellView);
    UIView *content = [cell contentView];
    LGClearIfNeutral(content);
    for (UIView *s in content.subviews) {
        if (s.bounds.size.width >= content.bounds.size.width - 1 &&
            s.bounds.size.height >= content.bounds.size.height - 1) LGClearIfNeutral(s);
    }

    if (!chip) {
        CGRect f = content.frame;
        NSValue *last = objc_getAssociatedObject(cell, &kLGInsetKey);
        if (!last || !CGRectEqualToRect(last.CGRectValue, f)) {
            CGFloat pad = 8 + LGF(LGK_SPACING) / 2.0;
            f = CGRectInset(f, pad, 0);
            content.frame = f;
            objc_setAssociatedObject(cell, &kLGInsetKey, [NSValue valueWithCGRect:f], LGRetain);
        }
    }
}

#pragma mark - Barras de vidrio

static UIBarAppearance *LGGlassAppearance(UIBarAppearance *ap, BOOL edge) {
    if (!ap || !LGB(LGK_ENABLED) || !LGB(LGK_BARS)) return ap;
    UIBarAppearance *c = [ap copy];
    [c configureWithTransparentBackground];
    if (!edge) c.backgroundEffect = [UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemUltraThinMaterial];
    c.backgroundColor = UIColor.clearColor;
    c.shadowColor = UIColor.clearColor;
    return c;
}

static BOOL LGTabCapsuleActive(void) {
    return LGB(LGK_ENABLED) && LGB(LGK_TAB) && !LGSystemIsAtLeast26();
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
    if (!LGB(LGK_ENABLED) || !LGB(LGK_BARS)) return;
    NSNumber *v = objc_getAssociatedObject(bar, &kLGBarVerKey);
    if (v.unsignedIntegerValue == LGPrefs.version) return;
    objc_setAssociatedObject(bar, &kLGBarVerKey, @(LGPrefs.version), LGRetain);
    UINavigationBarAppearance *std = bar.standardAppearance;
    bar.standardAppearance = std;
    bar.scrollEdgeAppearance = bar.scrollEdgeAppearance ?: std;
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
    BOOL want = LGB(LGK_ENABLED) && LGB(LGK_SEARCH) && !LGIsExcluded(tf);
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

#pragma mark - Botón flotante

@interface LGFloatingButton : UIView
@end

@implementation LGFloatingButton {
    LGGlassView *_glass;
    UIImageView *_icon;
    BOOL _tucked, _dragging;
    NSUInteger _token;
}

// Al hacer scroll el botón se aparta hacia el borde y se vuelve casi transparente
- (void)setTucked:(BOOL)tucked {
    if (_tucked == tucked) return;
    _tucked = tucked;
    CGFloat dx = self.center.x < CGRectGetMidX(self.superview.bounds) ? -30 : 30;
    [UIView animateWithDuration:0.35 delay:0 usingSpringWithDamping:0.8 initialSpringVelocity:0.4
                        options:UIViewAnimationOptionAllowUserInteraction | UIViewAnimationOptionBeginFromCurrentState
                     animations:^{
        self.alpha = tucked ? 0.35 : 1;
        self.transform = tucked ? CGAffineTransformScale(CGAffineTransformMakeTranslation(dx, 0), 0.85, 0.85) : CGAffineTransformIdentity;
    } completion:nil];
}

- (void)scrollActivity {
    if (!LGB(LGK_FLOAT_AUTOHIDE) || _dragging) return;
    NSUInteger token = ++_token;
    [self setTucked:YES];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.4 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        if (token == self->_token) [self setTucked:NO];
    });
}

- (instancetype)initWithFrame:(CGRect)frame {
    if ((self = [super initWithFrame:CGRectMake(0, 0, 50, 50)])) {
        _glass = [[LGGlassView alloc] initWithFrame:self.bounds];
        _glass.capsule = YES;
        [self addSubview:_glass];

        UIImageSymbolConfiguration *cfg = [UIImageSymbolConfiguration configurationWithPointSize:20 weight:UIImageSymbolWeightSemibold];
        UIImage *img = [UIImage systemImageNamed:@"drop.halffull" withConfiguration:cfg] ?: [UIImage systemImageNamed:@"sparkles" withConfiguration:cfg];
        _icon = [[UIImageView alloc] initWithImage:img];
        _icon.tintColor = UIColor.labelColor;
        _icon.contentMode = UIViewContentModeCenter;
        _icon.frame = self.bounds;
        [self addSubview:_icon];

        self.layer.shadowColor = UIColor.blackColor.CGColor;
        self.layer.shadowOpacity = 0.18;
        self.layer.shadowRadius = 8;
        self.layer.shadowOffset = CGSizeMake(0, 3);

        [self addGestureRecognizer:[[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(tap)]];
        [self addGestureRecognizer:[[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(pan:)]];
        UILongPressGestureRecognizer *lp = [[UILongPressGestureRecognizer alloc] initWithTarget:self action:@selector(hold:)];
        lp.minimumPressDuration = 0.6;
        [self addGestureRecognizer:lp];
    }
    return self;
}

- (void)tap {
    UIImpactFeedbackGenerator *h = [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleLight];
    [h impactOccurred];
    [LGSettingsViewController presentFromTopViewController];
}

- (void)hold:(UILongPressGestureRecognizer *)g {
    if (g.state != UIGestureRecognizerStateBegan) return;
    UIViewController *top = LGTopViewController();
    UIAlertController *a = [UIAlertController alertControllerWithTitle:@"Botón de LiquidWA"
        message:@"¿Ocultar el botón? Podrás abrir los ajustes agitando el iPhone o con 3 dedos, y volver a activarlo desde ahí."
        preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"Cancelar" style:UIAlertActionStyleCancel handler:nil]];
    [a addAction:[UIAlertAction actionWithTitle:@"Ocultar" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *x) {
        [LGPrefs savePref:@NO forKey:LGK_FLOAT_BUTTON notify:YES];
    }]];
    [top presentViewController:a animated:YES completion:nil];
}

- (CGRect)allowedArea {
    UIView *sv = self.superview;
    UIEdgeInsets in = sv.safeAreaInsets;
    return CGRectMake(in.left + 8 + 25, in.top + 8 + 25,
                      sv.bounds.size.width - in.left - in.right - 16 - 50,
                      sv.bounds.size.height - in.top - in.bottom - 16 - 50);
}

- (void)placeFromPrefs {
    CGRect area = [self allowedArea];
    CGFloat fx = 1, fy = 0.62;
    NSArray *parts = [[LGPrefs stringFor:LGK_FLOAT_POS] componentsSeparatedByString:@","];
    if (parts.count == 2) { fx = [parts[0] doubleValue]; fy = [parts[1] doubleValue]; }
    self.center = CGPointMake(area.origin.x + area.size.width * fx, area.origin.y + area.size.height * fy);
}

- (void)pan:(UIPanGestureRecognizer *)g {
    UIView *sv = self.superview;
    if (g.state == UIGestureRecognizerStateBegan) {
        _dragging = YES;
        _token++;
        _tucked = NO;
        self.alpha = 1;
        self.transform = CGAffineTransformIdentity;
    }
    CGPoint t = [g translationInView:sv];
    self.center = CGPointMake(self.center.x + t.x, self.center.y + t.y);
    [g setTranslation:CGPointZero inView:sv];
    if (g.state == UIGestureRecognizerStateEnded || g.state == UIGestureRecognizerStateCancelled) {
        _dragging = NO;
        CGRect area = [self allowedArea];
        CGFloat fx = self.center.x < CGRectGetMidX(sv.bounds) ? 0 : 1;   // se pega al borde más cercano
        CGFloat fy = MIN(MAX((self.center.y - area.origin.y) / MAX(area.size.height, 1), 0), 1);
        [LGPrefs savePref:[NSString stringWithFormat:@"%.0f,%.3f", fx, fy] forKey:LGK_FLOAT_POS notify:NO];
        [UIView animateWithDuration:0.35 delay:0 usingSpringWithDamping:0.7 initialSpringVelocity:0.5 options:0 animations:^{
            [self placeFromPrefs];
        } completion:nil];
    }
}

@end

static char kLGFloatKey;
static __weak LGFloatingButton *sFloatButton;

static void LGFloatingScrollActivity(void) {
    static CFAbsoluteTime last;
    CFAbsoluteTime now = CFAbsoluteTimeGetCurrent();
    if (now - last < 0.15) return;
    last = now;
    [sFloatButton scrollActivity];
}

static void LGUpdateFloatingButton(UIWindow *w) {
    if (!objc_getAssociatedObject(w, &kLGGestureKey) || !w.isKeyWindow || !w.rootViewController) return;
    LGFloatingButton *b = objc_getAssociatedObject(w, &kLGFloatKey);
    if (!LGB(LGK_FLOAT_BUTTON)) {
        if (b) { [b removeFromSuperview]; objc_setAssociatedObject(w, &kLGFloatKey, nil, LGRetain); }
        return;
    }
    if (!b) {
        b = [LGFloatingButton new];
        objc_setAssociatedObject(w, &kLGFloatKey, b, LGRetain);
    }
    sFloatButton = b;
    if (b.superview != w) { [w addSubview:b]; [b placeFromPrefs]; }
    else if (w.subviews.lastObject != b) [w bringSubviewToFront:b];
    b.hidden = sSettingsVisible;
}

#pragma mark - Abrir ajustes: 3 dedos · agitar · botón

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
            alertControllerWithTitle:@"LiquidWA 2.6 ✨"
                             message:@"Vidrio líquido activado.\n\nAbre los ajustes con el botón flotante de vidrio, agitando el iPhone o manteniendo 3 dedos en la pantalla.\n\nPor AZA"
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
    if ([wn containsString:@"Keyboard"] || [wn containsString:@"TextEffects"] || w.windowLevel > UIWindowLevelNormal) return;
    UILongPressGestureRecognizer *lp = [[UILongPressGestureRecognizer alloc]
        initWithTarget:LGGestureTarget.shared action:@selector(handle:)];
    lp.numberOfTouchesRequired = 3;
    lp.minimumPressDuration = 0.6;
    lp.cancelsTouchesInView = NO;
    lp.delaysTouchesBegan = NO;
    [w addGestureRecognizer:lp];
    objc_setAssociatedObject(w, &kLGGestureKey, lp, LGRetain);
    LGShowWelcomeIfNeeded();
    LGUpdateFloatingButton(w);
}

#pragma mark - Refresco en vivo

static void LGRefreshView(UIView *v) {
    if ([v isKindOfClass:LGFloatingButton.class]) return;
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
        LGUpdateFloatingButton(w);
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

// Si la celda es una tarjeta de LiquidWA, se ignoran los fondos que WhatsApp
// vuelve a poner al reutilizarla (por eso al bajar en Novedades se perdían)
%hook UITableViewCell
- (void)layoutSubviews {
    %orig;
    LGStyleCell(self);
}
- (void)setBackgroundConfiguration:(id)config {
    if (config && objc_getAssociatedObject(self, &kLGCardFlagKey)) { [self setNeedsLayout]; return; }
    %orig;
}
- (void)setAutomaticallyUpdatesBackgroundConfiguration:(BOOL)v {
    %orig(objc_getAssociatedObject(self, &kLGCardFlagKey) ? NO : v);
}
- (void)setBackgroundView:(UIView *)v {
    if (v && objc_getAssociatedObject(self, &kLGCardFlagKey) &&
        ![v isKindOfClass:LGCardBackgroundView.class] && ![v isKindOfClass:LGGlassView.class]) { [self setNeedsLayout]; return; }
    %orig;
}
- (void)setBackgroundColor:(UIColor *)c {
    if (objc_getAssociatedObject(self, &kLGCardFlagKey) && LGColorIsOpaque(c) && LGColorIsNeutral(c)) c = UIColor.clearColor;
    %orig(c);
}
%end

%hook UICollectionViewCell
- (void)layoutSubviews {
    %orig;
    LGStyleCell(self);
}
- (void)setBackgroundConfiguration:(id)config {
    if (config && objc_getAssociatedObject(self, &kLGCardFlagKey)) { [self setNeedsLayout]; return; }
    %orig;
}
- (void)setAutomaticallyUpdatesBackgroundConfiguration:(BOOL)v {
    %orig(objc_getAssociatedObject(self, &kLGCardFlagKey) ? NO : v);
}
- (void)setBackgroundView:(UIView *)v {
    if (v && objc_getAssociatedObject(self, &kLGCardFlagKey) &&
        ![v isKindOfClass:LGCardBackgroundView.class] && ![v isKindOfClass:LGGlassView.class]) { [self setNeedsLayout]; return; }
    %orig;
}
- (void)setBackgroundColor:(UIColor *)c {
    if (objc_getAssociatedObject(self, &kLGCardFlagKey) && LGColorIsOpaque(c) && LGColorIsNeutral(c)) c = UIColor.clearColor;
    %orig(c);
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
    if (LGB(LGK_ENABLED) && LGB(LGK_SEARCH) && !objc_getAssociatedObject(self, &kLGSearchBarKey) && !LGIsExcluded(self)) {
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
    LGUpdateFloatingButton(self);
}
- (void)layoutSubviews {
    %orig;
    LGUpdateFloatingButton(self);
}
- (void)motionEnded:(UIEventSubtype)motion withEvent:(UIEvent *)event {
    %orig;
    if (motion == UIEventSubtypeMotionShake && LGB(LGK_SHAKE) && self.isKeyWindow) {
        [LGSettingsViewController presentFromTopViewController];
    }
}
%end

%ctor {
    @autoreleasepool {
        // No cargar en extensiones (notificaciones, compartir, widgets…)
        if ([NSBundle.mainBundle.bundlePath hasSuffix:@".appex"]) return;
        [LGPrefs reload];
        %init;
        NSNotificationCenter *nc = NSNotificationCenter.defaultCenter;
        [nc addObserverForName:LGPrefsChangedNotification object:nil queue:NSOperationQueue.mainQueue
                    usingBlock:^(NSNotification *n) { LGRefreshAll(); }];
        // Tema según la hora: revisar cada 5 minutos si cambió la franja del día
        static NSInteger lastAuto = -1;
        lastAuto = LGAutoThemeIndex();
        [NSTimer scheduledTimerWithTimeInterval:300 repeats:YES block:^(NSTimer *t) {
            NSInteger now = LGAutoThemeIndex();
            if (now != lastAuto) {
                lastAuto = now;
                if (LGB(LGK_AUTO_THEME)) { [LGPrefs reload]; [LGPrefs notifyChanged]; }
            }
        }];
        [nc addObserverForName:LGSettingsVisibilityNotification object:nil queue:NSOperationQueue.mainQueue
                    usingBlock:^(NSNotification *n) {
            sSettingsVisible = [n.userInfo[@"visible"] boolValue];
            for (UIWindow *w in LGAllWindows()) LGUpdateFloatingButton(w);
        }];
    }
}
