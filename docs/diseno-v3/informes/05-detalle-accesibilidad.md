# 05 · Detalle visual y accesibilidad

Revisión sobre las capturas `before/` (claro y oscuro) y `before-min/` (ventana mínima) y sobre el código. No se ha ejecutado la app ni modificado código, así que VoiceOver y «ocultar valores» se han revisado solo leyendo el código. Las rutas son relativas a `Bezel/`. Las medidas en px son sobre las capturas reducidas (1280 px de ancho, aproximadamente puntos).

Severidad: **P0** se ve roto o filtra datos · **P1** rompe la calidad percibida o la accesibilidad · **P2** pulido.

## Lo que funciona (conservar)

- Serif para nombres y cifras grandes con capitales espaciadas para la marca: identidad clara.
- Fotos de catálogo sobre el «escenario» radial, en claro y en oscuro.
- `WatchTaskRow` reutilizada en Hoy y Cuidado, que además se recoloca bien en ventana estrecha.
- Acento, ámbar, rojo y verde pasan AA sobre `canvas` y `surface` en los dos modos (4,9 a 9,5:1).
- Catálogo de cadenas completo en español (1067 claves, ninguna sin traducción) y con plurales.
- Gráficas con descriptores para VoiceOver y animaciones que respetan «Reducir movimiento».

## P0

### 1. Hoy y Búsqueda no usan el fondo de la app
Píxel del fondo: Hoy `#212121` en oscuro y `#FFFFFF` en claro. Relojes, Cuidado y las demás usan `#0C111D` y `#F2F5FA`. Hoy, la primera pantalla, sale gris neutro con tarjetas azules encima; en claro, tarjetas blancas sobre blanco sin separación. Búsqueda igual (lista gris del sistema).
- `Features/Overview/OverviewView.swift:36-56`: falta `.cabinetBackground()`.
- `Features/Search/SearchResultsView.swift:16-49`: añadir `.cabinetBackground()`.

### 2. Dos azules de acento distintos
`Theme.accent` en oscuro es `#8DB8F7` (botones, enlaces, gráficas), pero `Resources/Assets.xcassets/AccentColor.colorset` es `#3D76CC` (selección lateral, segmentados, «Hecho», «Guardar», interruptores). Conviven en la misma vista: ficha → «Usar hoy» celeste y pestaña «Resumen» azul medio.
- Arreglo: un solo origen. Lo más simple es igualar `Theme.accent` y el AccentColor. Si se quieren dos tonos (relleno y texto), documentarlo como `accentFill`/`accentText` y usar siempre texto blanco sobre el relleno.

### 3. «Ocultar valores» filtra cifras
- `Features/DreamCollection/DreamCard.swift:77-81`: «600 € por encima del objetivo (9,8 %)» no lleva `.sensitive()`. Con la línea 26 borrosa, el valor se deduce junto al objetivo.
- `DreamCard.swift:66-74` (barra de progreso) y `:43` (sparkline) revelan proporción y tendencia.
- `Features/Insights/InsightsView.swift:91`: el caso contrario, se difuminan sección entera, nombres y rótulos; debe difuminarse solo la cifra de cada `tile`. Lo mismo en `:173-186` (marcas y años ilegibles).
- `Features/WatchDetail/WatchDetailView.swift:313`: la pestaña Valor entera se difumina, incluidos selector de rango y botones «Actualizar» y «Registrar valoración». Mover `.sensitive()` a gráfica y cifras.

## P1

### 4. Contraste del texto secundario (claro)
`.secondary` sale `#808080` sobre blanco = **3,95:1** (3,87 sobre `canvas`). Falla AA justo en el texto de 11 a 12,5 pt: cejas, motivos de tarea, referencia, «Último año», porcentajes negativos, rótulos de métricas, pie de Archivos. En las tarjetas del estado vacío baja a **2,9:1** (claro) y **3,2:1** (oscuro).

| Par | Ratio | Dónde | Propuesta |
|---|---|---|---|
| `.secondary` / surface, claro | 3,95 | toda la app | `Theme.textSecondary` claro `#55627A` (5,1 a 6,2) y oscuro `#A7B3C9` (≥5,3) |
| detalle en tarjeta de cristal | 2,9 / 3,2 | `NoWatchesView.swift:52,58` | `cabinetCard` en vez de `glassEffect` y el color anterior |
| `overdue` / `stageCentre`, oscuro | 4,01 | centro del héroe y escenarios | `overdue` oscuro `#F29080` (4,8) |
| secundario sobre banner de aviso, claro | 3,8 | `WatchDetailView.swift:230` | texto principal |
| `.tertiary` | 1,9 a 2,3 | «—» en `EventRow.swift:49`, `ImportPlanSheet.swift:25` | usar secundario |
| `hairline` / `surface` | 1,34 / 1,45 | bordes | decorativo, correcto; no usarlo como único indicador |

`.orange` del sistema (`WatchValueTab.swift:116`, `WatchServiceTab.swift:89,94`, `DocumentBrowser.swift:86`, `DocumentInspectorView.swift:49`) se queda en torno a 2,2:1 en claro. Sustituir por `Theme.soon` o `Theme.overdue`.

### 5. Las hojas tienen el título desalineado
En todas (Nuevo, Editar, Recordatorio, Servicio, Valoración, Uso, Medición) el título empieza en x=410 y el contenido del formulario en x=392: 18 px de desfase. Crear una cabecera de hoja común (serif, alineada a 20 pt) en lugar de `navigationTitle`.

### 6. Campos invisibles en formularios
- `Features/Service/ServiceRecordSheet.swift:52-58`: «Coste» muestra solo «EUR»; el campo (`labelsHidden`, sin `prompt`) no se ve.
- `Features/Valuation/RecordValuationSheet.swift`: «Valor de mercado estimado (EUR)» es solo un cursor.
- Referencia, Año, Taller y Nota vacíos, frente a Marca y Modelo con «Obligatorio».
- Arreglo: `prompt: Text("0")` en importes y `Text("Opcional")` en el resto.

### 7. Cifras distintas para lo mismo
- Lateral «Cuidado 2» y título «2 cosas para hacer ahora»; Hoy dice «4 cosas por hacer» y enlaza «Ver cuidado» (`OverviewView.swift:236` frente a `MaintenanceView.swift:66`). Poner «2 ahora · 2 próximas» en Hoy.
- El mismo Hublot: en Hoy «Revisa la precisión: +8,3 s/día» en ámbar; en Cuidado, dos frases en gris (`AttentionService.swift:67` frente a `MaintenanceOverview.swift:83`). Unificar motivo y color.
- Hoy solo destaca el primer botón (`OverviewView.swift:251`); Cuidado destaca todos los «Medir» (`MaintenanceView.swift:117`).

### 8. Vocabulario
- «Colección deseada» (lateral) → «Deseados» (título y selector). Usar «Deseados».
- «En colección / Deseados / **Vendido**»: poner «Vendidos». Además incluye archivados y su vacío dice «Nada archivado» (`MyWatchesView.swift:71`, `:98`).
- «Marcar como hecha» (`MaintenanceView.swift:119`) frente a «Marcar como hecho» (`WatchServiceTab.swift:97`, hoja de servicio). El sustantivo es «recordatorio»: «hecho».
- «marcha», «precisión», «Atención» y «Revisar marcha» para lo mismo: «marcha» para s/día y «precisión» para la valoración.
- «confianza **Alta**»: minúscula (`WatchTimingPanel.swift:71`).
- «hace 10 horas» como último uso del reloj puesto hoy: el uso es por día, mostrar «hoy» o «ayer» (`WatchTableView.swift:101`, `WatchDetailView.swift:279`).

### 9. Cadenas en inglés
- Código sin localizar: `WatchValueTab.swift:198` («Show All %d»; la clave «Show All %lld» ya existe), `ValueChart.swift:123` y `RateHistoryChart.swift:112` (valor de VoiceOver), `InsightsView.swift:121` («Wear distribution»), `DocumentBrowser.swift:194` («document»).
- Datos de ejemplo visibles (`Resources/PreviewData/SampleData.swift`): «Black», «Stainless steel», «Steel bracelet» (`:56-57` y resto de `Spec`), «Sample Retailer», «Sample City» (`:114-115`), «Sample note…» (`:135`), «Insurance Valuation.pdf», «Service Invoice», «Purchase Invoice», «Warranty Card» (`:303-320`), «Sample Service Centre». Pasarlos por `loc()` o escribirlos en español.
- «Datos de ejemplo (no es un valor real)» se repite en cada fila de actividad: decirlo una vez al pie.

### 10. Formatos de número y unidades
- «3200 €», «4900 €», «6250 €» junto a «78.300 €», «11.186 €». Es correcto según la RAE (cuatro cifras sin separador), pero en columnas de dinero y ejes parece un error. Recomendado como decisión de diseño: separador siempre, con un `NumberFormatter` con `minimumGroupingDigits = 1` en `Core/DesignSystem/Formatters.swift:11-41`.
- El negativo usa guion «-2,7», «-27,9 %»: usar el signo menos «−» en los formateadores (`:45-76`).
- «± 0,1 s/día», «± 0,4 s» y eje «+8»: unificar decimales y unidad.
- Eje «s/día» girado en el margen y cortado en la ficha (`RateHistoryChart.swift:107`): quitarlo y ponerlo en el título «Historial de marcha (s/día)».
- El campo «Precio de compra» muestra «6300» sin formato ni moneda.

### 11. Cabeceras, márgenes y anchos sin sistema
| Pantalla | x del título | Ancho máx. | Ceja |
|---|---|---|---|
| Hoy | 238 | 1100 | sí |
| Relojes, Deseados, Documentos | 238 | sin límite | sí |
| Cuidado | 321 | 900 | sí |
| Estadísticas | 321 (y=95 frente a 113) | 900 | **no** |
| Medición | 271 | otro | cabecera propia |

El título salta al cambiar de sección. Arreglo: un contenedor `ScreenScaffold` con `padding(Spacing.xl)`, un solo `maxWidth` alineado a la izquierda (o centrado en todas) y ceja siempre.

- Radios 22, 18, 16, 14 y 12 (`Theme.swift:23`, `OverviewView.swift:90,215`, `WatchDetailView.swift:123,230,299`): dejar 18 para tarjetas y 12 para elementos interiores.
- Padding de tarjeta 20, 16 y 14.
- Títulos de sección: serif 20 en Hoy y Estadísticas, sans 13 en la ficha («Uso», «Valor estimado», «Documentos»).
- Cinco estilos de botón: cápsula `cabinet`, gris del sistema («Añadir…», «Importar documento…», «Registrar otro día…», «Actualizar precio»), `glass`, `borderedProminent` y enlace. Usar `cabinet` en todo el contenido y dejar los del sistema a hojas y barra.
- `DreamCard` y `WatchCard` son dos tarjetas distintas: imagen insertada frente a sangrada, modelo 18 frente a 17 pt, precio serif frente a sans, solo una tiene elevación al pasar el ratón.

### 12. VoiceOver y teclado
- `Components/Charts/WearCalendar.swift:32-35`: 182 días resumidos en «N días», y el detalle solo existe con el ratón. Añadir `AXChartDescriptor` o un resumen por mes. Visualmente faltan meses, días de la semana y leyenda.
- `Components/WatchCard/WatchCard.swift:64`: `.combine` lee «4900 €, −27,9 %» sin contexto. Dar `accessibilityLabel` («Hublot Classic Fusion, valor…, ha bajado un 27,9 %, revisar marcha»).
- Tabla (`WatchTableView.swift:74`): ganancia y porcentaje en una sola cadena separada por dos espacios; pérdida y ganancia sin color ni icono. Separar y alinear a la derecha, igual que los importes.
- `Features/Shell/SidebarView.swift:38-41`: las insignias se leen como número suelto; añadir `accessibilityValue` («2 pendientes»).
- Tarjetas con `.focusEffectDisabled()` (`WatchGalleryView.swift:30`, `DreamCollectionView.swift:65`): al tabular no se ve el foco hasta pulsar una flecha.
- SYNC (`TimingSyncSheet.swift:81`): la hora se actualiza cada 50 ms; marcar `.accessibilityAddTraits(.updatesFrequently)`.

## P2

- Estado vacío: los tres títulos caen a y=557, 558 y 552 porque los iconos tienen alturas distintas (`NoWatchesView.swift:47-51`): fijar `.frame(height: 32)`.
- Galería: 3 de 7 relojes son esferas dibujadas que parecen de otra app junto a las fotos. Mejorar `WatchDial` o dar datos de catálogo al ejemplo. El recorte del brazalete del Speedmaster muestra muescas en la base.
- Miniaturas de documentos: cuadrados blancos vacíos, invisibles en claro (`Components/DocumentThumbnail.swift:13-22`): borde `hairline` e icono del tipo superpuesto.
- Tablas oscuras: filas alternas grises que rellenan el vacío y chocan con el azul; `.alternatingRowBackgrounds(.disabled)` y fondo `canvas`. La tabla de Archivos tiene altura fija con filas vacías (`WatchDocumentsTab.swift`).
- Gráfica de valor: «Compra 6300 €» se solapa con la línea y el botón de ampliar tapa la esquina del trazado (`ValueChart.swift:45-52,83`): etiqueta a la derecha y botón en la cabecera.
- Ficha en ventana mínima: el nombre se parte en dos líneas y «Foto de catálogo · Dials» ocupa todo el pie de la foto, pegado al borde. Mover el crédito a un `help` o bajo la imagen en formato compacto (`WatchImageView.swift:56-62`).
- Búsqueda: icono de reloj genérico en vez de `WatchThumbnail` (`SearchResultsView.swift:21`).
- Comparar: título sans y «Hecho» de sistema; la tabla deja ~140 px vacíos a la derecha.
- Ayuda: sin la serif de la app y con «SYNC» sin explicar.
- Nuevo reloj: gran hueco vacío bajo las secciones plegadas; ajustar la altura al contenido.

## Orden sugerido
1. Puntos 1, 2 y 3 (cambios pequeños, gran efecto).
2. `Theme.textSecondary` y sustitución de `.orange` (punto 4).
3. Componentes comunes: `ScreenScaffold`, cabecera de hoja, botón y tarjeta (puntos 5 y 11).
4. Textos y formatos (puntos 6 a 10).
5. VoiceOver y pulido.

Tras aplicar cambios conviene comprobar en la app con VoiceOver, «Aumentar contraste» y «Ocultar valores»; nada de eso se ha probado en ejecución.
