# LiquidWA ✨ — Liquid Glass para WhatsApp

Tweak (.dylib) que le da a WhatsApp un estilo de cristal líquido: chats en tarjetas flotantes de cristal, filtros en cápsula, fondo degradado con color, barras y buscador de cristal. Desarrollado por **AZA**.

## Qué hace

- **Liquid Glass real en iOS 26** (`UIGlassEffect` de Apple). En iOS 15–18 usa un desenfoque de cristal equivalente.
- **Chats en tarjetas flotantes** con bordes redondeados, brillo y borde fino.
- **Filtros en cápsula** (Todos · No leídos · Grupos…).
- **Fondo degradado** con 5 temas: Verde WhatsApp, Azul océano, Morado, Neutro y Atardecer (con modo oscuro).
- **Barras superiores, barra de pestañas y buscador** de cristal.
- **Ajustes de WhatsApp** con celdas semitransparentes.
- **Panel de ajustes con vista previa en vivo**: transparencia, redondeo, separación, bordes, tipo de cristal (Regular/Claro) y qué elementos activar.

## Cómo abrir los ajustes

Mantén pulsada la pantalla con **3 dedos** en WhatsApp. La primera vez sale un aviso con botón para abrirlos.

## Compilar desde el iPhone (GitHub Actions)

1. Crea un repo nuevo en GitHub y sube **todo el contenido** de esta carpeta (incluida `.github/workflows/build.yml`).
2. Ve a **Actions → Compilar LiquidWA → Run workflow** (o simplemente haz un push).
3. Al terminar, descarga el artifact **LiquidWA**: trae `LiquidWA.dylib` y el `.deb`.
4. Si creas un tag `v1.0.0`, se publica un Release con los archivos.

## Inyectar

Inyecta `LiquidWA.dylib` en el IPA de WhatsApp con AZASing, ESign o Feather y firma normalmente. Se puede combinar con otros tweaks (WA++, Watusi…), aunque si otro tweak también cambia colores o fondos, puede haber choques visuales.

## Si una pantalla se ve rara

LiquidWA no depende de clases internas de WhatsApp (que cambian en cada versión): modifica los componentes de iOS que usa la app. Si alguna pantalla queda mal:

1. Ve a esa pantalla, abre los ajustes (3 dedos) → **Copiar clases de la pantalla**.
2. Escribe en **Excluir** una palabra del nombre de esa clase (por ejemplo `Status, Call`).

La conversación (burbujas sobre tu fondo de pantalla), el teclado, la cámara y los stickers se excluyen automáticamente.
