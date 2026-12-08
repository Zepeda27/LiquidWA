# LiquidWA 2.7 ✨ — Liquid Glass para WhatsApp

Tweak (.dylib) que le da a WhatsApp un estilo de vidrio líquido. Desarrollado por **AZA**.

## Novedades de la 2.7

- Arreglo: al salir de un chat, la lista de Chats ya no pierde el vidrio (la barra del chat que se cerraba la confundía).
- Se quitó «Forma idéntica a WhatsApp»; las burbujas usan el estilo LiquidWA con colita propia.

## Novedades de la 2.6 (retirada en 2.7)

- **Forma idéntica a WhatsApp**: la burbuja de vidrio copia el redondeo, las esquinas de los mensajes seguidos y la colita real de cada burbuja. Solo cambia el material.

## Novedades de la 2.5

- Arreglo: el chat ahora se reconoce aunque la barra de escribir esté separada en piezas (+, campo, cámara, micrófono). Ya no salen tarjetas detrás de cada mensaje y el color de las burbujas se reemplaza otra vez.

## Novedades de la 2.4

- Arreglo: en **Novedades** (y cualquier lista larga) las tarjetas ya no se pierden al bajar; WhatsApp no puede repintarlas.
- **Botón flotante inteligente**: al hacer scroll se aparta al borde y se vuelve transparente, y regresa al parar.
- **Resaltar chats no leídos**: la tarjeta brilla con el color del tema cuando tiene mensajes sin leer.
- **Tema OLED**: negro puro con toques de color (ahorra batería en pantallas OLED).
- **Tema según la hora**: cambia solo durante el día (mañana, tarde, atardecer, noche, madrugada).

## Novedades de la 2.3

- **Reemplazar colores de WhatsApp**: se quitan el fondo y la colita originales de las burbujas; solo se ven tus colores de LiquidWA.
- **Colita de vidrio propia** en las burbujas que la llevan.
- **Degradado del tema en mis burbujas**.
- **Brillo que se mueve al inclinar el iPhone** (efecto especular en todo el vidrio).
- **Colores aurora**: las manchas del fondo cambian de tono lentamente.
- Vista previa fija arriba en el panel (2.2), con modo compacto al tocarla.

## Novedades de la 2.1

- **Novedades / Estados** ahora también con fondo de tema y tarjetas de vidrio (funciona en listas transparentes).
- **Burbujas con la forma exacta**: el vidrio copia la silueta de cada burbuja, incluida la **colita**.
- **Color «Tema»** en las paletas: tus burbujas toman el color del tema y cambian solas al cambiar de tema.
- **Fondo del tema en el chat** (opcional): reemplaza el fondo de pantalla del chat por el degradado del tema.
- Detección del chat más precisa (por la barra de escribir).

## Novedades de la 2.0

- **Acceso fácil a los ajustes**: botón flotante de vidrio (se puede arrastrar y se pega al borde), **agitar el iPhone** o mantener **3 dedos** en la pantalla.
- **Vidrio dentro del chat**: burbujas de vidrio y barra de escribir de vidrio.
- **Vidrio sin color por defecto**: totalmente transparente; el color solo aparece si lo eliges.
- **Paletas de colores**: color del vidrio, de tus burbujas, de las burbujas recibidas y del fondo (con 14 colores rápidos + selector libre).
- **Tamaño de burbuja** (80–120 %), **redondeo de burbuja** y cuánto se ve el **color original** de WhatsApp.
- **Opacidad del vidrio** y **desenfoque** por separado.
- **Fondo animado** (las manchas de color se mueven lento).
- **Sombra suave** bajo las tarjetas.
- **Compartir tema**: copia tu configuración como código y pégala en otro iPhone.
- **Ajustes de WhatsApp** con celdas de vidrio real (no color sólido).

## Compilar (GitHub Actions)

1. Sube todo el contenido de esta carpeta a tu repo (incluido `.github/workflows/build.yml` o tu `main.yml`).
2. **Actions → Compilar LiquidWA → Run workflow**.
3. Descarga el artifact **LiquidWA** → `LiquidWA.dylib`.
4. Inyéctalo con AZASing y firma.

## Si una pantalla se ve rara

Abre el panel desde esa pantalla → **Copiar clases de la pantalla** y escribe en **Excluir** una palabra de esa clase. Si las burbujas del chat no cambian, copia las clases desde dentro de un chat y envíalas para ajustar la detección.
