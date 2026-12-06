// LiquidWA 2.4 — Liquid Glass para WhatsApp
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

static BOOL LGViewHasTextView(UIView *v, int depth) {
    for (UIView *s in v.subviews) {
        if ([s isKindOfClass:UITextView.class]) return YES;
        if (depth < 6 && LGViewHasTextView(s, depth + 1)) return YES;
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

// Vista ancha, en la parte baja, que contiene un UITextView = barra de escribir
static UIView *LGFindComposerIn(UIView *root, UIScrollView *list) {
    CGFloat W = root.bounds.size.width, H = root.bounds.size.height;
    NSMutableArray<UIView *> *queue = [NSMutableArray arrayWithArray:root.subviews];
    NSMutableArray<UIView *> *next = [NSMutableArray array];
    for (int depth = 0; depth < 4 && queue.count; depth++) {
        for (UIView *s in queue) {
            if (s.hidden || s == list || s.alpha < 0.05) continue;
            if ([list isDescendantOfView:s]) { [next addObjectsFromArray:s.subviews]; continue; }
            CGRect f = [s convertRect:s.bounds toView:root];
            if (f.size.width >= W * 0.9 && f.size.height >= 36 && f.size.height <= 220 &&
                f.origin.y > H * 0.35 && LGViewHasTextView(s, 0)) return s;
            [next addObjectsFromArray:s.subviews];
        }
        queue = next;
        next = [NSMutableArray array];
    }
    return nil;
}

// Devuelve la barra de escribir del chat al que pertenece la lista (o nil si no es un chat)
static UIView *LGComposerForList(UIScrollView *list) {
    UIViewController *vc = LGViewControllerForView(list);
    if (!vc) return nil;
    LGWeakBox *box = objc_getAssociatedObject(vc, &kLGComposerKey);
    UIView *bar = box.obj;
    if (bar && bar.window) return bar;

    // Buscar como mucho una vez por segundo (layoutSubviews se llama al hacer scroll)
    NSNumber *last = objc_getAssociatedObject(vc, &kLGComposerTimeKey);
    CFAbsoluteTime now = CFAbsoluteTimeGetCurrent();
    if (last && now - last.doubleValue < 1.0) return nil;
    objc_setAssociatedObject(vc, &kLGComposerTimeKey, @(now), LGRetain);

    UIView *found = LGFindComposerIn(vc.view, list);
    if (!found && vc.isFirstResponder) {
        UIView *acc = vc.inputAccessoryView;
        if (acc && LGViewHasTextView(acc, 0)) found = acc;
    }
    if (!found) return nil;
    if (!box) {
        box = [LGWeakBox new];
        objc_setAssociatedObject(vc, &kLGComposerKey, box, LGRetain);
    }
    box.obj = found;
    return found;
}

// Lista de mensajes = lista grande en una pantalla que tiene barra de escribir
static BOOL LGIsChatList(UIScrollView *sv) {
    if (!LGB(LGK_ENABLED) || !sv.window) return NO;
    CGSize s = sv.bounds.size;
    if (s.width < 250 || s.height < 250 || LGIsHorizontalCollection(sv)) return NO;
    if (LGIsExcluded(sv)) return NO;
    return LGComposerForList(sv) != nil;
}

static void LGStyleChatChrome(UIScrollView *list) {
    UIView *bar = LGComposerForList(list);
    if (!bar) return;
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

static char kLGOrigBgViewKey;

// Antes solo se aceptaban listas sin backgroundView; Novedades trae uno propio
// (vacío o de color liso) y por eso se quedaba sin fondo ni tarjetas.
static BOOL LGCanReplaceBackgroundView(UIScrollView *sv) {
    UIView *bv = [(id)sv backgroundView];
    if (!bv) return YES;
    if ([bv isKindOfClass:LGBackdropView.class]) return NO;
    // Fondo de pantalla con imagen (p. ej. dentro del chat): no se toca
    NSMutableArray<UIView *> *queue = [NSMutableArray arrayWithObject:bv];
    for (int i = 0; i < 40 && queue.count; i++) {
        UIView *v = queue.firstObject;
        [queue removeObjectAtIndex:0];
        if ([v isKindOfClass:UIImageView.class] && ((UIImageView *)v).image) return NO;
        if (v.layer.contents) return NO;
        [queue addObjectsFromArray:v.subviews];
    }
    return YES;
}

static void LGStyleList(UIScrollView *sv) {
    BOOL chat = LGIsChatList(sv);
    BOOL want = LGB(LGK_ENABLED) && LGB(LGK_GRADIENT) && (!chat || LGB(LGK_CHAT_BG));
    BOOL styled = LGListIsStyled(sv);

    if (!want && styled) {
        objc_setAssociatedObject(sv, &kLGListStyledKey, nil, LGRetain);
        if ([[(id)sv backgroundView] isKindOfClass:LGBackdropView.class])
            [(id)sv setBackgroundView:objc_getAssociatedObject(sv, &kLGOrigBgViewKey)];
        objc_setAssociatedObject(sv, &kLGOrigBgViewKey, nil, LGRetain);
        sv.backgroundColor = objc_getAssociatedObject(sv, &kLGOrigBgKey);
        styled = NO;
    } else if (want && !styled && sv.window && LGCanReplaceBackgroundView(sv) && !LGIsExcluded(sv)) {
        // Listas a pantalla completa, opacas o transparentes (p. ej. Novedades)
        BOOL fullWidth = sv.bounds.size.width >= sv.window.bounds.size.width * 0.9;
        BOOL eligible = chat || (fullWidth && LGIsVerticalList(sv));
        if (eligible) {
            objc_setAssociatedObject(sv, &kLGOrigBgKey, sv.backgroundColor ?: UIColor.clearColor, LGRetain);
            objc_setAssociatedObject(sv, &kLGOrigBgViewKey, [(id)sv backgroundView], LGRetain);
            objc_setAssociatedObject(sv, &kLGListStyledKey, @YES, LGRetain);
            sv.backgroundColor = UIColor.clearColor;
            [(id)sv setBackgroundView:[[LGBackdropView alloc] initWithFrame:sv.bounds]];
            styled = YES;
        }
    }

    if ([sv isKindOfClass:UITableView.class]) LGStyleSeparators((UITableView *)sv);
    if (styled && !chat && LGB(LGK_CARDS) && [sv isKindOfClass:UICollectionView.class]) LGHideSeparatorViews(sv);
    if (chat) LGStyleChatChrome(sv);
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

#pragma mark Todas las capas de color de la burbuja (2.4)

// WhatsApp a veces pinta el verde/gris en una capa interna (no en la vista que
// detectamos). Aquí se buscan todas las capas que cubren la burbuja y se atenúan.
static char kLGFillsKey, kLGOrigLayerBgKey, kLGSetLayerBgKey;

static void LGRestoreLayerBg(CALayer *l) {
    if (!l) return;
    id orig = objc_getAssociatedObject(l, &kLGOrigLayerBgKey);
    if (orig) l.backgroundColor = (__bridge CGColorRef)orig;
    objc_setAssociatedObject(l, &kLGOrigLayerBgKey, nil, LGRetain);
    objc_setAssociatedObject(l, &kLGSetLayerBgKey, nil, LGRetain);
}

static void LGFadeLayerBg(CALayer *l, CGFloat keep) {
    id set = objc_getAssociatedObject(l, &kLGSetLayerBgKey);
    id orig = objc_getAssociatedObject(l, &kLGOrigLayerBgKey);
    if (!orig || !set || !l.backgroundColor || !CGColorEqualToColor((__bridge CGColorRef)set, l.backgroundColor)) {
        if (!l.backgroundColor) return;
        orig = (__bridge id)l.backgroundColor;   // WhatsApp lo cambió: nuevo original
        objc_setAssociatedObject(l, &kLGOrigLayerBgKey, orig, LGRetain);
    }
    CGColorRef o = (__bridge CGColorRef)orig;
    CGColorRef c = CGColorCreateCopyWithAlpha(o, CGColorGetAlpha(o) * keep);
    l.backgroundColor = c;
    objc_setAssociatedObject(l, &kLGSetLayerBgKey, (__bridge id)c, LGRetain);
    CGColorRelease(c);
}

static void LGRestoreFills(UIView *cell) {
    NSArray<LGWeakBox *> *list = objc_getAssociatedObject(cell, &kLGFillsKey);
    for (LGWeakBox *b in list) {
        CALayer *l = b.obj;
        if (!l) continue;
        if ([l isKindOfClass:CAShapeLayer.class]) LGRestoreFadeShape((CAShapeLayer *)l);
        LGRestoreLayerBg(l);
    }
    objc_setAssociatedObject(cell, &kLGFillsKey, nil, LGRetain);
}

static BOOL LGLayerIsText(CALayer *l) {
    id d = l.delegate;
    return [d isKindOfClass:UILabel.class] || [d isKindOfClass:UITextView.class] ||
           [d isKindOfClass:LGGlassView.class] ||
           ([d isKindOfClass:UIImageView.class] && !LGIsStretchable(((UIImageView *)d).image) && ((UIImageView *)d).image);
}

static BOOL LGLayerHasColor(CALayer *l) {
    // Ya atenuada por nosotros: sigue contando (si no, parpadea)
    if (objc_getAssociatedObject(l, &kLGOrigLayerBgKey) || objc_getAssociatedObject(l, &kLGOrigFillKey)) return YES;
    if (l.backgroundColor && CGColorGetAlpha(l.backgroundColor) > 0.02) return YES;
    if ([l isKindOfClass:CAShapeLayer.class]) {
        CAShapeLayer *s = (CAShapeLayer *)l;
        return s.path && s.fillColor && CGColorGetAlpha(s.fillColor) > 0.02;
    }
    return NO;
}

// ¿La capa cubre casi toda la burbuja? (así no se tocan fotos, iconos ni la hora)
static BOOL LGLayerCovers(CALayer *l, CALayer *ref, CGSize size) {
    CGRect f = [ref convertRect:l.bounds fromLayer:l];
    if ([l isKindOfClass:CAShapeLayer.class] && ((CAShapeLayer *)l).path)
        f = [ref convertRect:CGPathGetBoundingBox(((CAShapeLayer *)l).path) fromLayer:l];
    return f.size.width >= size.width * 0.8 && f.size.height >= size.height * 0.8 &&
           f.size.width <= size.width * 1.25 + 12 && f.size.height <= size.height * 1.25 + 12;
}

static void LGCollectFills(CALayer *layer, CALayer *ref, CGSize size, int depth, NSSet *skip, NSMutableArray *out) {
    if (layer.hidden || LGLayerIsText(layer)) return;
    if (![skip containsObject:layer] && LGLayerHasColor(layer) && LGLayerCovers(layer, ref, size)) [out addObject:layer];
    if (depth >= 5) return;
    for (CALayer *l in layer.sublayers) LGCollectFills(l, ref, size, depth + 1, skip, out);
}

static void LGFadeAllFills(UIView *cell, UIView *bubble, UIView *shapeView, UIView *glass, NSSet *skip, CGFloat keep) {
    NSMutableArray<CALayer *> *found = [NSMutableArray array];
    CGSize size = shapeView.bounds.size;
    LGCollectFills(bubble.layer, shapeView.layer, size, 0, skip, found);
    // Fondos hermanos del mismo tamaño (a veces el color está al lado, no dentro)
    UIView *parent = shapeView.superview;
    for (UIView *s in parent.subviews) {
        if (s == shapeView || s == bubble || s == glass || s.hidden || LGViewHasText(s, 0)) continue;
        CGRect a = s.frame, b = shapeView.frame;
        if (fabs(a.origin.x - b.origin.x) > 8 || fabs(a.origin.y - b.origin.y) > 8 ||
            fabs(a.size.width - b.size.width) > 16 || fabs(a.size.height - b.size.height) > 16) continue;
        LGCollectFills(s.layer, shapeView.layer, size, 0, skip, found);
    }

    // Restaurar lo que ya no está en la burbuja (celda reutilizada)
    NSMutableArray<LGWeakBox *> *old = objc_getAssociatedObject(cell, &kLGFillsKey);
    NSMutableArray<LGWeakBox *> *now = [NSMutableArray array];
    for (LGWeakBox *bx in old) {
        CALayer *l = bx.obj;
        if (!l) continue;
        if ([found containsObject:l]) [now addObject:bx];
        else {
            if ([l isKindOfClass:CAShapeLayer.class]) LGRestoreFadeShape((CAShapeLayer *)l);
            LGRestoreLayerBg(l);
        }
    }
    for (CALayer *l in found) {
        BOOL known = NO;
        for (LGWeakBox *bx in now) if (bx.obj == l) { known = YES; break; }
        if (!known) { LGWeakBox *bx = [LGWeakBox new]; bx.obj = l; [now addObject:bx]; }
        if ([l isKindOfClass:CAShapeLayer.class] && ((CAShapeLayer *)l).fillColor) LGFadeShape((CAShapeLayer *)l, keep);
        if (l.backgroundColor) LGFadeLayerBg(l, keep);
    }
    objc_setAssociatedObject(cell, &kLGFillsKey, now, LGRetain);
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

// Busca la colita (vistas o capas pequeñas en la esquina inferior). Si hide = YES, la oculta.
static BOOL LGFindTails(UIView *cell, UIView *bubble, UIView *glass, BOOL hide) {
    BOOL found = NO;
    UIView *parent = bubble.superview;
    CGRect bf = bubble.frame;
    NSMutableArray<UIView *> *views = [NSMutableArray arrayWithArray:parent.subviews];
    [views addObjectsFromArray:bubble.subviews];
    for (UIView *v in views) {
        if (v == bubble || v == glass || [v isKindOfClass:LGGlassView.class] || [v isKindOfClass:UILabel.class]) continue;
        if (v.hidden || LGViewHasText(v, 0)) continue;
        CGRect f = v.superview == parent ? v.frame : [bubble convertRect:v.frame toView:parent];
        if (!LGIsTailRect(f, bf)) continue;
        found = YES;
        if (hide && v.alpha > 0.01) {
            LGRememberTail(cell, v, v.alpha);
            v.alpha = 0;
        }
    }
    // Capas dibujadas a mano que se salen por la esquina
    NSMutableArray<CALayer *> *layers = [NSMutableArray arrayWithArray:bubble.layer.sublayers ?: @[]];
    for (CALayer *l in layers) {
        if (l.hidden || l == glass.layer) continue;
        CGRect f = [bubble.layer convertRect:l.bounds fromLayer:l];
        if ([l isKindOfClass:CAShapeLayer.class] && ((CAShapeLayer *)l).path) {
            CGRect pb = CGPathGetBoundingBox(((CAShapeLayer *)l).path);
            f = [bubble.layer convertRect:pb fromLayer:l];
        }
        f = [bubble convertRect:f toView:parent];
        if (!LGIsTailRect(f, bf)) continue;
        found = YES;
        if (hide && l.opacity > 0.01) {
            LGRememberTail(cell, l, l.opacity);
            l.opacity = 0;
        }
    }
    return found;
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
    LGRestoreFills(cell);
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

    // ---- Colita: la de WhatsApp se oculta y LiquidWA dibuja la suya ----
    BOOL hasTail = NO;
    if (!maskImage) {
        hasTail = LGFindTails(cell, bubble, g, replace);
        if (!replace) LGRestoreTails(cell);
    }
    CGRect frame = shapeView.frame;
    if (replace && !maskImage) {
        CGFloat radius = MAX(LGF(LGK_BUBBLE_RADIUS), 1);
        if (hasTail && LGB(LGK_BUBBLE_TAIL)) {
            // El vidrio crece un poco para que quepa la colita
            UIEdgeInsets grow = mine ? UIEdgeInsetsMake(0, 0, 2, 8) : UIEdgeInsetsMake(0, 8, 2, 0);
            frame = CGRectMake(frame.origin.x - grow.left, frame.origin.y, frame.size.width + grow.left + grow.right, frame.size.height + grow.bottom);
            CGRect r = CGRectMake(grow.left, 0, shapeView.bounds.size.width, shapeView.bounds.size.height);
            maskPath = LGBubblePathWithTail(r, radius, mine);
        } else {
            maskPath = nil;   // burbuja redondeada simple con el redondeo de LiquidWA
        }
    }

    // ---- Vidrio detrás ----
    UIView *parent = shapeView.superview;
    if (g.superview != parent ||
        [parent.subviews indexOfObject:g] > [parent.subviews indexOfObject:shapeView]) {
        [parent insertSubview:g belowSubview:shapeView];
    }
    g.frame = frame;
    CGAffineTransform st = shapeView.transform;
    g.maskTransform = CGAffineTransformMakeScale(st.a < 0 ? -1 : 1, st.d < 0 ? -1 : 1);
    g.maskImage = maskImage;
    g.maskPath = maskPath;
    g.fixedRadius = MAX(LGF(LGK_BUBBLE_RADIUS), 1);
    g.tintOverride = LGC(mine ? LGK_MY_BUBBLE : LGK_OTHER_BUBBLE);
    g.gradientTint = mine && LGB(LGK_BUBBLE_GRADIENT);
    g.solidTint = replace;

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
    if (replace && fadeView && fadeView != bubble) LGClearIfNeutral(bubble);

    // Cualquier otra capa con el verde/gris de WhatsApp dentro o al lado de la burbuja
    NSMutableSet *skip = [NSMutableSet set];
    if (fadeView) [skip addObject:fadeView.layer];
    if (fillShape) [skip addObject:fillShape];
    if (replace || keep < 0.99) LGFadeAllFills(cell, bubble, shapeView, g, skip, keep);
    else LGRestoreFills(cell);

    // ---- Tamaño (anclado a su lado para no salirse de la pantalla) ----
    CGFloat s = LGF(LGK_BUBBLE_SCALE);
    CATransform3D tr = CATransform3DIdentity;
    if (fabs(s - 1) > 0.005) {
        CGFloat tx = (mine ? 1 : -1) * (cw / 2) * (1 - s);
        tr = CATransform3DMakeAffineTransform(CGAffineTransformMake(s, 0, 0, s, tx, 0));
    }
    if (!CATransform3DEqualToTransform(content.layer.sublayerTransform, tr)) content.layer.sublayerTransform = tr;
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
    // Antes las listas transparentes (Novedades) quedaban fuera: ahora vale cualquier
    // lista a pantalla completa, aunque no tenga fondo.
    BOOL fullWidth = list.window && ls.width >= list.window.bounds.size.width * 0.9;
    BOOL opaqueList = LGListIsStyled(list) || LGColorIsOpaque(list.backgroundColor) || fullWidth;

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

// ---- Tarjeta de vidrio de la celda (2.4) ----
// Las celdas modernas (listas de iOS 14+, SwiftUI) usan backgroundConfiguration y
// lo vuelven a poner en cada cambio de estado, borrando el backgroundView. Por eso
// solo se veía el vidrio en la fila seleccionada. Ahora la tarjeta va dentro de la
// configuración y se vuelve a meter cada vez que WhatsApp la cambia.
static char kLGCardViewKey, kLGCardSelKey;

static LGCardBackgroundView *LGCardFor(id cell) {
    return objc_getAssociatedObject(cell, &kLGCardViewKey);
}

static UIBackgroundConfiguration *LGConfigWithCard(id cell, UIBackgroundConfiguration *bc) {
    LGCardBackgroundView *card = LGCardFor(cell);
    if (!card || !bc) return bc;
    if (bc.customView == card && CGColorGetAlpha((bc.backgroundColor ?: UIColor.clearColor).CGColor) < 0.01) return bc;
    UIBackgroundConfiguration *c = [bc copy];
    c.customView = card;
    c.backgroundColor = UIColor.clearColor;
    c.visualEffect = nil;
    c.strokeWidth = 0;
    c.cornerRadius = 0;
    c.backgroundInsets = NSDirectionalEdgeInsetsZero;
    return c;
}

static void LGUpdateCardState(id cell) {
    LGCardBackgroundView *card = LGCardFor(cell);
    if (!card) return;
    BOOL on = [cell isHighlighted] || [cell isSelected];
    if (card.highlighted != on) card.highlighted = on;
}

static void LGInstallCard(id cell, BOOL chip) {
    LGCardBackgroundView *card = LGCardFor(cell);
    if (!card) {
        card = [LGCardBackgroundView new];
        objc_setAssociatedObject(cell, &kLGCardViewKey, card, LGRetain);
    }
    card.capsule = chip;

    UIBackgroundConfiguration *bc = [cell respondsToSelector:@selector(backgroundConfiguration)] ? [cell backgroundConfiguration] : nil;
    if (bc) {
        UIBackgroundConfiguration *nc = LGConfigWithCard(cell, bc);
        if (nc != bc) [cell setBackgroundConfiguration:nc];
    } else if ([cell backgroundView] != card) {
        [cell setBackgroundView:card];
    }
    // Sin el gris de selección del sistema: la tarjeta se ilumina sola
    if (!objc_getAssociatedObject(cell, &kLGCardSelKey)) {
        UIView *clear = [UIView new];
        clear.backgroundColor = UIColor.clearColor;
        objc_setAssociatedObject(cell, &kLGCardSelKey, clear, LGRetain);
    }
    UIView *sel = objc_getAssociatedObject(cell, &kLGCardSelKey);
    if ([cell selectedBackgroundView] != sel) [cell setSelectedBackgroundView:sel];
    LGUpdateCardState(cell);
}

static void LGRemoveCard(id cell) {
    LGCardBackgroundView *card = LGCardFor(cell);
    // Tarjetas de la versión anterior (2.3)
    if (!card && [[cell backgroundView] isKindOfClass:LGCardBackgroundView.class]) {
        [cell setBackgroundView:nil];
        if ([[cell selectedBackgroundView] isKindOfClass:LGCardBackgroundView.class]) [cell setSelectedBackgroundView:nil];
        return;
    }
    if (!card) return;
    objc_setAssociatedObject(cell, &kLGCardViewKey, nil, LGRetain);
    if ([cell backgroundView] == card) [cell setBackgroundView:nil];
    if ([cell respondsToSelector:@selector(backgroundConfiguration)]) {
        UIBackgroundConfiguration *bc = [cell backgroundConfiguration];
        if (bc.customView == card) {
            UIBackgroundConfiguration *c = [bc copy];
            c.customView = nil;
            c.backgroundColor = nil;
            [cell setBackgroundConfiguration:c];
        }
    }
    if ([cell selectedBackgroundView] == objc_getAssociatedObject(cell, &kLGCardSelKey)) [cell setSelectedBackgroundView:nil];
    [card removeFromSuperview];
    objc_setAssociatedObject(cell, &kLGInsetKey, nil, LGRetain);
}

static void LGStyleCell(UIView *cellView) {
    id cell = cellView;
    UIScrollView *list = LGListForCell(cellView);

    // Celdas del chat → burbujas de vidrio
    if (list && LGIsChatList(list)) { LGRemoveCard(cell); LGStyleBubbleCell(cellView); return; }
    if (objc_getAssociatedObject(cell, &kLGBubbleGlassKey)) LGClearBubbleCell(cellView);

    LGCellKind kind = LGB(LGK_ENABLED) ? LGKindForCell(cellView, list) : LGCellNone;

    if (kind != LGCellGrouped) LGUnstyleGroupedCell(cellView);
    if (kind == LGCellNone || kind == LGCellGrouped) {
        LGRemoveCard(cell);
        if (kind == LGCellGrouped) LGStyleGroupedCell(cellView);
        return;
    }

    BOOL chip = (kind == LGCellChip);
    LGInstallCard(cell, chip);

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
    CGPoint t = [g translationInView:sv];
    self.center = CGPointMake(self.center.x + t.x, self.center.y + t.y);
    [g setTranslation:CGPointZero inView:sv];
    if (g.state == UIGestureRecognizerStateEnded || g.state == UIGestureRecognizerStateCancelled) {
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
            alertControllerWithTitle:@"LiquidWA 2.4 ✨"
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
- (void)setBackgroundView:(UIView *)v {
    // Si WhatsApp pone su fondo después, se guarda y se mantiene el del tema
    if (LGListIsStyled(self) && v && ![v isKindOfClass:LGBackdropView.class]) {
        objc_setAssociatedObject(self, &kLGOrigBgViewKey, v, LGRetain);
        if ([self.backgroundView isKindOfClass:LGBackdropView.class]) return;
        v = [[LGBackdropView alloc] initWithFrame:self.bounds];
    }
    %orig(v);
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
- (void)setBackgroundView:(UIView *)v {
    // Si WhatsApp pone su fondo después, se guarda y se mantiene el del tema
    if (LGListIsStyled(self) && v && ![v isKindOfClass:LGBackdropView.class]) {
        objc_setAssociatedObject(self, &kLGOrigBgViewKey, v, LGRetain);
        if ([self.backgroundView isKindOfClass:LGBackdropView.class]) return;
        v = [[LGBackdropView alloc] initWithFrame:self.bounds];
    }
    %orig(v);
}
%end

%hook UITableViewCell
- (void)layoutSubviews {
    %orig;
    LGStyleCell(self);
}
- (void)setBackgroundConfiguration:(UIBackgroundConfiguration *)bc {
    %orig(LGConfigWithCard(self, bc));
}
- (void)setHighlighted:(BOOL)h animated:(BOOL)a {
    %orig;
    LGUpdateCardState(self);
}
- (void)setSelected:(BOOL)s animated:(BOOL)a {
    %orig;
    LGUpdateCardState(self);
}
%end

%hook UICollectionViewCell
- (void)layoutSubviews {
    %orig;
    LGStyleCell(self);
}
- (void)setBackgroundConfiguration:(UIBackgroundConfiguration *)bc {
    %orig(LGConfigWithCard(self, bc));
}
- (void)setHighlighted:(BOOL)h {
    %orig;
    LGUpdateCardState(self);
}
- (void)setSelected:(BOOL)s {
    %orig;
    LGUpdateCardState(self);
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
        [nc addObserverForName:LGSettingsVisibilityNotification object:nil queue:NSOperationQueue.mainQueue
                    usingBlock:^(NSNotification *n) {
            sSettingsVisible = [n.userInfo[@"visible"] boolValue];
            for (UIWindow *w in LGAllWindows()) LGUpdateFloatingButton(w);
        }];
    }
}
