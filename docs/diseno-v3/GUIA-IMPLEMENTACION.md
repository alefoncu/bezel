# Guía de implementación «Catálogo» (para quien edite vistas)

Referencia visual: maquetas en `/private/tmp/claude-501/s/874984274165/scratchpad/canvas/png/*.png`. Informe 01 (dirección de arte) manda en aspecto; 02, 03 y 05 en funcionamiento y detalle.

## Reglas
- Si no es un reloj o un control, no lleva caja: sin tarjetas rellenas ni bordes redondeados alrededor de contenido. Secciones con `ChapterHeading(title:) { nota o acción }` (filete + título 13 semibold) o `.cabinetCard()` (ya es solo un filete arriba). Filas separadas por `Divider()`.
- Toda raíz de pantalla: `.cabinetBackground()`, márgenes `Theme.margin` (32), contenido alineado a la izquierda con `maxWidth: 1100` y centrado (`.frame(maxWidth: 1100, alignment: .leading).frame(maxWidth: .infinity)`), y `ScreenHeader(title:eyebrow:)` arriba (eyebrow es ahora un resumen a la derecha del título).
- Serif (`.display`) solo en nombres de reloj y títulos de pantalla. Cifras: `.figure(size)` (SF light tabular).
- Colores: `Theme.ink/ink2/ink3/accent/accentWash/hairline/plate/soon/overdue/good`. Nunca `.orange`, `.red`.
- Botones: `.buttonStyle(.cabinetPrimary)` (uno por pantalla), `.cabinet`, `.cabinetLink`.
- Fotos: `WatchThumbnail(watch:size:)`, `WatchImageView(watch:maxPixelSize:)` sobre lámina (`.watchStage()` ya incluido), radio `Theme.plateRadius`, sin degradados ni nada superpuesto.
- Tablas: `.alternatingRowBackgrounds(.disabled)`, `.scrollContentBackground(.hidden)`, cifras a la derecha.
- `.sensitive()` solo en cifras de dinero, no en secciones enteras ni en controles.

## Cadenas
No edites `Localizable.xcstrings`. Toda cadena nueva en inglés apúntala en tu fichero `docs/diseno-v3/cadenas/<tu-letra>.json` como `{"English key": "Español"}` (con `%lld`/`%@` igual que en código; para plurales `{"one": "...", "other": "..."}`). Las claves que ya existen en el catálogo no hace falta.

## Convivencia
Hay otras personas editando otros archivos a la vez. Edita SOLO los tuyos. No toques Core/DesignSystem, Components, App, Features/Shell, Overview, Collection (salvo lo asignado), WatchDetail, Wear. Compila con tu propio `-derivedDataPath`; si falla en un archivo que no es tuyo, espera y reintenta. No lances los tests completos ni abras la app (las capturas las hago yo). No hagas commits. Los tests de `BezelTests` deben seguir compilando.
