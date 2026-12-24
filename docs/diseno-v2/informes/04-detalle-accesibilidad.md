# 04 · Detalle y accesibilidad (Bezel)

Método: revisión de las capturas de `docs/diseno-v2/antes/` y lectura del código. Contrastes medidos sobre píxeles de las capturas (mínimo WCAG para texto normal: 4,5:1). No se ha ejecutado la app ni probado VoiceOver: lo relativo a VoiceOver, clic y teclado sale de leer el código. Rutas relativas a `Bezel/`. Severidad: P0 rompe o se ve roto · P1 molesta claramente · P2 pulido.

## Lo que está bien (conservar)
- El modo oscuro tiene buen contraste en el texto secundario (5,8:1).
- El estado de salud usa símbolo + palabra, no solo color (`Components/HealthBadge.swift`).
- Los gráficos tienen descriptor de audio y los valores privados se ocultan a VoiceOver.
- La fotografía de los relojes y la jerarquía marca/modelo funcionan.

## P0 · Roto

| # | Captura | Archivo:línea | Problema | Arreglo |
|---|---|---|---|---|
| 1 | insights-dark | `Components/Charts/BarChartView.swift:21-32` | Las barras tachan los nombres de los relojes (todo el bloque «Uso» es ilegible). Afecta también a «Composición», que usa el mismo componente. | Sustituir el `Chart` por filas propias: `Grid` con nombre (ancho fijo, truncado) · barra proporcional · valor alineado a la derecha. Cada fila, un elemento de accesibilidad. |
| 2 | list-dark | `Features/Collection/WatchTableView.swift:18-99` | La tabla se corta a 1200 pt: «Últim…», «hace», «el añ». | Ocultar por defecto «Último uso» (`.defaultVisibility(.hidden)`) y reducir ideales (Reloj 190, G/P 140). Ensanchar Referencia (min 150): hoy sale `310.30.4…0.01.001`. |
| 3 | (sin captura: diálogos de borrado) | `Features/Shell/RootView.swift:183`; `Features/Documents/DocumentBrowser.swift:60` | El título se construye como `String` y sale en inglés: «Delete 3 watches?», «Delete 2 documents?». | `locf("Delete %lld watches?", n)` y `locf("Delete %lld documents?", n)`; añadir la primera clave a `Localizable.xcstrings` (la segunda ya está). |
| 4 | detail-care-dark/light, timing-dark | `Components/Charts/RateHistoryChart.swift:121` | Selector «7D 30D 3M 1Y ALL» en inglés: `Text($0.rawValue)` no se localiza (las traducciones existen: «7 D», «1 A», «Todo»). | Añadir `label` a `TimingRange` (como `HistoryRange`) o `Text(loc($0.rawValue))`. |
| 5 | detail-dream-dark | `Features/WatchDetail/WatchDetailView.swift:216`; `Components/Metrics/MetricView.swift:16` | «600 € por encima del objetivo…» truncado: se pierde el porcentaje. | `lineLimit(2)` en `MetricView` o partir en valor «+600 €» y detalle «9,8 % por encima». |
| 6 | min-watches-dark | `Features/Collection/MyWatchesView.swift:33-45`; `Features/Shell/RootView.swift:39` | En ventana mínima, «En colección/Deseados/Vendido» y galería/lista desaparecen en «»» y la búsqueda queda en icono. | Mover el selector de ámbito al contenido (cabecera fija bajo la barra) y dejar en la barra solo vista y añadir. |

## P1 · Formato de números
- **«4900 €» junto a «17.800 €»** (watches, list, care, compare, insights, detalle, ejes). Es la regla por defecto de `es_ES` (y la recomienda la RAE para 4 cifras), pero en columnas y rejillas parece un error. Si se quiere separador siempre: en `Core/DesignSystem/Formatters.swift:9-36` usar `NumberFormatter` con `minimumGroupingDigits = 1`. Comprobado en este Mac: `FormatStyle` da «4900 €» y `NumberFormatter` con esa propiedad da «4.900 €». Aplicarlo en `string`, `signedString` y `compactString`; cachear el formateador.
- **Tablas:** cifras alineadas a la izquierda (list-dark). Añadir `.alignment(.numeric)` a precio, valor, ganancia y precisión (`WatchTableView.swift:52-85`). Separar «-1900 € -27,9 %» en dos columnas o con «·» (línea 69).
- **Galería:** «-27,9 %  +8,3 s/día» sin etiqueta: no se sabe qué es (`Components/WatchCard/WatchCard.swift:44-54`). Color + flecha para la variación y `.help`/`accessibilityLabel` («Desde la compra…», «Marcha…»).
- «confianza **A**lta» a mitad de frase: `.lowercased()` en `Features/Timing/WatchTimingPanel.swift:71` y `RateHistoryChart.swift:87` (ya se hace en `TimingSyncSheet.swift:147`).

## P1 · Idioma
- **«Full service», «Water resistance test»** (today, care, detalle): son datos de ejemplo escritos en inglés, `Resources/PreviewData/SampleData.swift:125,129`. Usar `loc(...)` (ya hay «Servicio completo» y «Prueba de resistencia al agua»). Los datos ya guardados seguirán en inglés.
- Igual con documentos «Insurance Valuation», «Warranty Card», «Sample Retailer», «Sample City» (`SampleData.swift:114-115, 304-320`).
- **«SYNC»** (sheet-timing): `TimingSyncSheet.swift:69-85`. Traducir como «Marcar» / «Pulsa Marcar en ese instante».
- **VoiceOver en inglés:** resumen del gráfico de valor «From … on … to …» (`ValueChart.swift:123`), «N sessions. Latest rate» (`RateHistoryChart.swift:112`), «Wear distribution, …» (`InsightsView.swift:115`). Pasar por `locf`.
- Errores de restauración en inglés: `Core/Reports/CollectionRestore.swift:12-13`.

## P1 · Terminología
| Concepto | Variantes vistas | Propuesta |
|---|---|---|
| Lista de deseos | «Deseados», «Deseado», «Colección deseada», «reloj deseado» | «Deseados» (pestaña y título) |
| Mi colección | «En colección», «Mis relojes», «Mi colección», «Relojes», «Tu colección» | «Mi colección»; revisar «Muévelo primero a Mis relojes» frente al botón «Mover a mi colección…» |
| Exactitud | «Precisión», «Marcha», «Medición», «Última marcha» | «Marcha» = cifra s/día; «Precisión» = juicio; «Medición» = acción |
| Mantenimiento | «Cuidado», «Mantenimiento», «servicio», «revisión» | «Cuidado» (sección), «revisión» (evento) |
| Archivo | «Archivos», «Documentos», «Papeles» | «Documentos» |
| Estado | «Vendido» (singular, incluye archivados) junto a «Deseados» | «Vendidos» (`MyWatchesView.swift:83`) |

- **Misma tarea, distinta acción:** en Hoy el botón es «Registrar servicio» (`OverviewView.swift:117`) y en Cuidado «Marcar como hecha» (`MaintenanceView.swift:99`).
- **Recuentos que no cuadran:** «4 cosas por hacer» (Hoy) frente a «2 cosas para hacer ahora» (Cuidado, con 4 filas). Unificar: «2 ahora · 2 próximas».

## P1 · Contraste y modo claro
| Elemento | Medido | Archivo:línea | Arreglo |
|---|---|---|---|
| Verde «+3200 € desde la compra», «Excelente» sobre tarjeta clara | **1,96:1** | `OverviewView.swift:189`; `WatchDetailView.swift:232`; `HealthBadge.swift:9` | Color de catálogo «Positive»: claro ≈ #1A7F37, oscuro el actual. Igual para naranja («Atención») y rojo. |
| «Excelente» pequeño sobre blanco | 2,18:1 | `HealthBadge.swift:19` | Ídem |
| Secundario en claro (marca, referencia, subtítulos, pies) | 3,9:1 | `WatchCard.swift:18,26,53` y general | Para `.caption`, usar un color propio ≥4,5:1 (≈ #6B6B6B) |
| Texto de las tarjetas de inicio vacío (oscuro, cristal) | 3,1:1 | `NoWatchesView.swift:51` | `.foregroundStyle(.primary.opacity(0.75))` |
| Fotos atenuadas al asomar por el borde: parecen deshabilitadas (min-watches) | opacidad 0,55 | `WatchGalleryView.swift:15-19` | Quitar el `scrollTransition` |

- El punto de urgencia rojo/naranja solo se distingue por color y está oculto a VoiceOver (`MaintenanceView.swift:92`, `OverviewView.swift:93`). Usar símbolos distintos o el texto «Vencida».
- El aviso del detalle tiene fondo naranja aunque esté vencido en rojo (`WatchDetailView.swift:190`).
- «Bueno» es azul en `HealthBadge.swift:10` y verde en `WatchDetailView.swift:232`. Unificar.

## P1 · Recortes, solapes y alineación
- **Fotos recortadas** (dream, detalle, hoy): `scaledToFill` corta brazalete y corona, sobre todo en 4:3 (`WatchImageView.swift:29`; `DreamCard.swift:13`). Usar `scaledToFit` con margen para fotos de catálogo.
- El enlace «Foto de catálogo · Dials» tapa el reloj (`WatchImageView.swift:38-45`). Ponerlo debajo, junto a «Foto».
- Botón «Ampliar» encima de la rejilla y del primer dato (`ValueChart.swift:45-53`, `RateHistoryChart.swift:41-49`): subirlo a la fila del título. La etiqueta «Compra 6300 €» pisa la línea (`ValueChart.swift:83`): anclarla abajo o con fondo. Puntos cortados en el borde izquierdo: `.chartXScale(range: .plotDimension(padding: 8))`.
- Etiqueta «s/día» girada 90° (`RateHistoryChart.swift:107`): quitarla y ponerla en el título «Historial de marcha (s/día)».
- Archivos: la tabla embebida reserva 4 filas para 1 documento, con franjas vacías y una cortada (detail-files; `WatchDocumentsTab.swift:25`). Ajustar al número real.
- «Tarjeta de garan…» en ventana mínima (`MissingPapersStrip.swift:30`): `ViewThatFits` con la lista debajo del nombre.
- «Vacheron Constantin Overseas» centrado y desalineado (insights; `InsightsView.swift:239`): `Button { } label: { Text(title).multilineTextAlignment(.leading) }`.
- Inicio vacío: los tres títulos quedan a alturas distintas (`NoWatchesView.swift:45-53`). Icono en caja fija de 32 pt y contenido alineado arriba.
- Hojas: el título está 16 pt más a la derecha que las secciones (todas las `sheet-*`; p. ej. `WatchFormView.swift:93`). Cabecera propia alineada con el formulario.
- Galería: hueco grande entre modelo y referencia por `reservesSpace` (`WatchCard.swift:22`). Reservar el alto al final del bloque de texto.

## P1 · VoiceOver, teclado y clic
- Campos vacíos de formularios sin borde ni indicación: «Referencia», «Año», «Coste», «Valor estimado», «Nota» parecen texto fijo; solo responde la zona derecha (`WatchFormView.swift:44-45`, `RecordValuationSheet.swift:21`). Añadir `prompt:` («Opcional», «0 €») a todos.
- «Ajustes» (barra lateral) es `.plain` sin `contentShape`: el hueco a la derecha del texto puede no responder (`SidebarView.swift:16-20`). Añadir `.contentShape(.rect)` y alto ≥ 28 pt.
- Galería y Deseados con `focusEffectDisabled()` (`WatchGalleryView.swift:30`, `DreamCollectionView.swift:62`): con Tab no se ve el foco. Pintar el aro de selección al enfocar.
- Tarjetas de reloj con `onTapGesture` en vez de `Button` (`WatchGalleryView.swift:21`): con Control total por teclado no son alcanzables una a una.
- «Añadir…» se anuncia solo con el reloj (`MissingPapersStrip.swift:33`); incluir qué papel falta.
- Botones repetidos «Medir» / «Registrar servicio» sin nombre del reloj (`OverviewView.swift:115-121`, `MaintenanceView.swift:97-99`): `accessibilityLabel`.
- Importe en `plural(...)` y fechas completas están bien; el reloj de referencia anuncia «Hora de referencia» pero el label sustituye al valor (`TimingSyncSheet.swift:79`): usar `accessibilityValue`.

## P2
- Estadísticas y Documentos se abren sin fila marcada en la barra ni botón Atrás (`App/Navigation/AppSection.swift:43-48`; insights-dark, documents-dark).
- El icono de «Hoy» es un gráfico de línea (`AppSection.swift:26`): mejor `sun.max` o `checklist`.
- La búsqueda mantiene el título «Hoy» y las filas no indican que abren nada (search-dark; `SearchResultsView.swift:53-63`): título «Resultados» y miniatura.
- El selector de periodo de «Uso» flota solo a la derecha (`InsightsView.swift:92-100`): junto al encabezado.
- «Más detalles» usa chevron abajo/arriba (`ServiceRecordSheet.swift:66`) y el formulario de reloj chevron derecha/abajo (`WatchFormView.swift:126`). Unificar.
- Miniaturas de documentos: cuadrados blancos sin información (documents-dark); usar el símbolo del tipo si la vista previa es casi blanca.
- Separador suelto bajo la caja de papeles en Cuidado (`MaintenanceView.swift:77-79`): `.listRowSeparator(.hidden)`.
- «hace 14 meses» frente a «hace 2,2 años» (`WatchHealthService.swift:128`): «hace 2 años y 2 meses».
