# Bezel · Crítica HIG macOS 26/27 y Liquid Glass

Base: las 36 capturas de `docs/diseno-v2/antes/` y el código de `Bezel/`. No hay capturas de Ajustes, barra de menús, Ayuda, hojas de importación ni ventana individual de reloj: lo que digo de Ajustes y barra de menús sale solo del código. No se ha ejecutado la app. Los fragmentos de API más delicados (NavigationStack + sidebar, hero, toolbar, glass, inspector, Charts, Form, ConcentricRectangle) pasan `swiftc -typecheck` contra el SDK con destino macOS 27; son bocetos, no código integrado.

## Diagnóstico en una frase

Es una app correcta y ordenada, pero **genérica**: parece un gestor de tareas con relojes en miniatura. Falta jerarquía (todo pesa igual), la fotografía no manda, la navegación esconde la mitad de la app y el cristal está donde no debe (contenido) y falta donde sí (controles flotantes, borde de scroll, hero).

---

## 1. Estructura de ventana

**Me gusta:** `NavigationSplitView` estándar, ventana por reloj (`WindowGroup` con `UUID`), comandos de menú completos, atajos ⌘1/⌘2/⌘F, ancho mínimo declarado.

**No me gusta**
- Navegación al detalle hecha a mano (`openWatchID` sustituye la vista, botón «Atrás» propio). Se destruye la galería o la tabla, así que se pierden scroll y foco; no hay transición ni gesto nativo.
- Ninguna pantalla limita su ancho: en Hoy el botón «Medir» queda a más de 1.500 px (captura @2x) del nombre al que pertenece; en Relojes, con 7 piezas, media ventana está vacía.
- Con la ventana mínima, el selector En colección/Deseados/Vendido **desaparece tras `>>`** (`min-watches-dark`). Es la navegación principal de la sección.

**Solución**
```swift
NavigationStack(path: $router.path) {
    SectionContentView(router: router)
        .navigationDestination(for: UUID.self) { OpenWatchView(watchID: $0, router: router) }
}
// Páginas de lectura:
content.frame(maxWidth: 960).frame(maxWidth: .infinity)
```

## 2. Sidebar

**Me gusta:** limpia, con material de sistema, Ajustes abajo.

**No me gusta**
- Solo tres filas. **Documentos, Estadísticas y Medición están escondidos en el menú Visualización**: casi nadie los encontrará. 80 % de la sidebar vacía.
- Deseados y Vendidos son «colecciones» y viven en un control segmentado de la toolbar.
- El icono de «Hoy» es un gráfico de línea (`chart.line.uptrend.xyaxis`), que significa estadísticas.
- Sin contadores ni badges.

**Solución**
```swift
List(selection: selection) {
    Label("Hoy", systemImage: "sun.max").tag(AppSection.overview).badge(pendientes)
    Section("Colección") {
        Label("Relojes", systemImage: "watch.analog").tag(AppSection.myWatches).badge(7)
        Label("Deseados", systemImage: "heart").tag(AppSection.dreamCollection)
        Label("Vendidos", systemImage: "archivebox").tag(AppSection.sold)   // caso nuevo
    }
    Section("Cuidado") {
        Label("Pendientes", systemImage: "wrench.and.screwdriver").tag(AppSection.maintenance)
        Label("Medición", systemImage: "gauge.with.needle").tag(AppSection.timing)
        Label("Documentos", systemImage: "doc.text").tag(AppSection.documents)
    }
    Section("Análisis") {
        Label("Estadísticas", systemImage: "chart.bar.xaxis").tag(AppSection.insights)
    }
}
```
Con fila para cada pantalla desaparece el apaño de `sidebarRow` y el riesgo de selección `nil` que comenta el código.

## 3. Toolbar, materiales, color y controles

**Me gusta:** toolbar unificada con cristal de sistema, búsqueda a la derecha, subtítulos con recuento.

**No me gusta**
- El «+» cambia de significado según la sección; en Deseados pasa a ser `sparkles` (hoy se lee como «IA»).
- En el detalle, «+» (añadir *otro* reloj) va pegado a «Editar» este. El título repite marca, modelo y referencia que ya están en el hero.
- Sin agrupación ni separadores: añadir, filtro, vista y búsqueda son píldoras sueltas.
- **No hay color de marca**: `Assets.xcassets` solo tiene `Contents.json`; todo es azul de sistema. El naranja se usa para todo (puntos, banner, papeles, avisos).
- **Liquid Glass en la capa de contenido** (`WatchCard` en hover/selección, las tres tarjetas de `NoWatchesView`). HIG reserva el cristal para controles y navegación.
- Tarjetas `.quaternary.opacity(0.5)` con radios 10/12/14 sin criterio; parecen botones deshabilitados y no son clicables.
- Mezcla de botones cápsula y rectangulares, y de tamaños, en una misma vista.

**Solución**
```swift
ToolbarItemGroup { Button("Editar", systemImage: "pencil") {…}; Button("Comparar", systemImage: "square.split.2x1") {…} }
ToolbarSpacer(.fixed)
ToolbarItem(placement: .primaryAction) { Button("Añadir reloj", systemImage: "plus") {…} }
```
- Añadir `AccentColor` (p. ej. un azul tinta profundo o un latón, con variante oscura). Semánticos: rojo = vencido, naranja = próximo, verde = bien; nada más.
- Selección de tarjeta: anillo de acento y fondo `.selection`, hover con sombra o escala 1,01. Sin `glassEffect`.
- Un radio para superficies y `ConcentricRectangle` para lo anidado:
```swift
ConcentricRectangle(corners: .concentric(minimum: 8)).fill(.quaternary)
    .containerShape(.rect(cornerRadius: 20))
```
- Bajo la toolbar: `.scrollEdgeEffectStyle(.soft, for: .top)`; barras propias con `.safeAreaBar(edge:)` en vez de `.safeAreaInset` + `.background(.bar)`.

## 4. Errores visibles (arreglar antes que el estilo)

1. **Estadísticas:** las barras de uso tapan los nombres de los relojes. Ilegible.
2. **Medición:** el rango muestra «7D 30D 3M 1Y ALL» sin traducir: `TimingRangePicker` usa `Text($0.rawValue)` en lugar de `$0.label`.
3. **Lista** al tamaño de las capturas: la última columna sale cortada («Últim», «hace…»).
4. **Ventana mínima:** selector de colección oculto en el desbordamiento.
5. **Deseados:** `scaledToFill` en 4:3 decapita los relojes (brazalete y parte de la caja).
6. **Mezcla de idiomas:** «Full service», «Water resistance test», «Insurance Valuation» (parecen datos de ejemplo), «SYNC».
7. Mismo ítem, acción distinta: Omega *Full service* ofrece «Registrar servicio» en Hoy y «Marcar como hecha» en Cuidado. Y los recuentos («4 cosas» / «2 cosas») parecen contradecirse.
8. Ajustes ▸ Apariencia habla de un «fondo en movimiento» que ya no existe (`HeroBackdrop` está borrado).
9. En «Más valioso», el nombre en dos líneas queda centrado y desalineado (botón `.link`).

---

## 5. Pantalla por pantalla

### Hoy
**Me gusta:** orden correcto (qué hacer, qué llevo, cuánto vale); acción en cada fila.
**No me gusta:** el titular «4 cosas por hacer» convierte la portada de un coleccionista en una lista de deberes. Ningún reloj se ve grande (miniaturas de 44 pt). Dos tercios vacíos. «Mostrar los 4» para esconder **una** fila. La evolución del valor, lo más atractivo, está oculta tras un botón. «+3200 €» en verde claro con poco contraste.
**Solución:** hero del reloj de hoy (foto 320-360 pt, nombre grande, «Cambiar», «Medir»); al lado, valor con gráfico siempre visible; debajo, pendientes compactos (mostrar hasta 5) y una tira horizontal «Hace tiempo que no usas».
```swift
ScrollView {
    VStack(spacing: Spacing.xl) {
        WatchImageView(…)          // a sangre
            .frame(height: 340)
            .backgroundExtensionEffect()   // se prolonga bajo sidebar y toolbar
        …
    }
}
.scrollEdgeEffectStyle(.soft, for: .top)
```
Aviso: el efecto luce con fotos a sangre; con recortes de catálogo sobre gris conviene un fondo degradado propio detrás y aplicar el efecto a ese fondo. El texto y los botones van fuera de la vista extendida.

### Relojes · galería
**Me gusta:** la mejor pantalla: foto primero, jerarquía marca/modelo, navegación con teclado, menú contextual.
**No me gusta:** tres de siete tarjetas son un hueco gris con un icono de reloj inteligente (todos los Rolex), lo que arruina la colección. Las fotos tocan los bordes superior e inferior. `lineLimit(2, reservesSpace:)` abre un hueco entre modelo y referencia. «-27,9 % +8,3 s/día» sin etiquetas ni color. `scrollTransition` atenúa tarjetas (parecen deshabilitadas). Sin ordenación ni filtros.
**Solución:** `scaledToFit` con 8-12 % de margen sobre una bandeja constante; marcador de posición propio (silueta analógica + «Añadir foto»); quitar la referencia de la tarjeta (o mostrarla en hover); una sola línea de datos; menú Ordenar (marca, valor, último uso); deslizador de tamaño como en Fotos; quitar el `scrollTransition`.

### Relojes · lista
**Me gusta:** `Table` nativa, ordenable, columnas personalizables, menú contextual, doble clic.
**No me gusta:** sin miniatura; columnas cortadas; cifras alineadas a la izquierda; referencia truncada por el medio; importe y porcentaje de ganancia apretados en una celda; sin totales.
**Solución:** miniatura 28 pt en la primera columna; `.alignment(.trailing)` en columnas numéricas; ocultar por defecto Año, Último servicio y Último uso; barra inferior con total y ganancia; inspector al seleccionar:
```swift
.inspector(isPresented: $router.isInspectorPresented) {
    WatchInspector(ids: router.selectedWatchIDs)
        .inspectorColumnWidth(min: 260, ideal: 300, max: 380)
}
```
Selección = vistazo en el inspector; doble clic o Intro = ficha completa. Vale igual para galería.

### Ficha del reloj (cabecera y Resumen)
**Me gusta:** acciones diarias a la vista; banner con su botón; tres cifras que responden a tres preguntas; referencia seleccionable.
**No me gusta:** la foto mide 150 pt, el protagonista es diminuto; crédito «Foto de catálogo · Dials» encima de la foto; menú «Foto» colgando debajo. Cabecera + banner + métricas + selector ocupan casi el 60 % de la ventana (en la mínima no se ve contenido de la pestaña). La cabecera se repite en las cuatro pestañas. «Uso» es una lista interminable de fechas.
**Solución:** hero de dos columnas con foto ≥320 pt y `backgroundExtensionEffect`; crédito como pie de foto en `.caption2`; cambiar foto por menú contextual o arrastre; aviso como fila fina bajo el nombre; las tres cifras sin caja, en una línea, y clicables para saltar a su pestaña. Acciones agrupadas:
```swift
GlassEffectContainer(spacing: 12) {
    HStack(spacing: 12) {
        Button("Usar hoy", systemImage: "checkmark") {…}.buttonStyle(.glassProminent)
        Button("Medir", systemImage: "scope") {…}.buttonStyle(.glass)
    }.controlSize(.extraLarge)
}
```
Uso: calendario anual tipo mapa de calor (`Chart` con `RectangleMark`, semana × día) y debajo las 5 últimas fechas. Pestañas en la toolbar (`ToolbarItem(placement: .principal)` con `Picker` segmentado) para que sigan accesibles al hacer scroll.

### Ficha · Valor
**Me gusta:** gráfico sobrio con línea de compra, selección al pasar el ratón, accesibilidad cuidada; separar compra, mercado y seguro.
**No me gusta:** cinco controles en la fila del título; botón de ampliar encima de la rejilla; etiqueta «Compra 6300 €» pisada por la línea; curva `.monotone` que suaviza datos mensuales; eje solo con años.
**Solución:** cifra grande + variación del periodo como cabecera del gráfico; rangos debajo; «Actualizar» y «Registrar» en un menú; `.annotation(position: .bottom, alignment: .trailing)` para la compra; degradado en el área; bloques Compra/Mercado/Seguro en tres columnas.

### Ficha · Cuidado y pantalla Medición
**Me gusta:** la cifra de marcha enorme es excelente; razones en lenguaje claro; gráfico con incertidumbre.
**No me gusta:** viñetas heterogéneas (✓, ●, ⚠) sin alineación; dos tablas con scroll dentro de un scroll; «Doble clic para ver» como instrucción; en Medición el reloj se elige en un menú de la toolbar y no se ve su foto.
**Solución:** dial/banda de tolerancia (`RectangleMark` ±6 s/día tras la línea de marcha); sesiones como lista con `NavigationLink`; historial de mediciones dentro de cada sesión; en Medición, columna de relojes con miniatura y última marcha a la izquierda.

### Ficha · Archivos
**Me gusta:** `Table` + Vista rápida con Espacio + arrastrar y soltar.
**No me gusta:** altura fija que dibuja franjas vacías; miniatura de PDF en blanco; texto de ayuda permanente; «Especificaciones» (dato esencial) escondido al final de Archivos.
**Solución:** `LazyVGrid` de documentos y fotos (miniaturas de 120 pt); especificaciones a Resumen como `Grid` de dos columnas.

### Ficha de reloj deseado
**Me gusta:** métricas de objetivo claras; CTA «Mover a mi colección».
**No me gusta:** «Distancia al objetivo» truncada con «…»; sin gráfico en Resumen; seis filas idénticas «Datos de ejemplo (no es un valor real)».
**Solución:** gráfico de precio con `RuleMark` del objetivo arriba; el origen del dato una sola vez.

### Deseados
**Me gusta:** tarjetas grandes con sparkline y distancia al objetivo; orden «Más cerca».
**No me gusta:** recorte de la foto; sparkline azul sin referencia al objetivo; que baje el precio (bueno aquí) se ve gris.
**Solución:** `scaledToFit`; línea de objetivo en el sparkline; `Gauge(value:)` lineal de proximidad; bajada en verde.

### Cuidado
**Me gusta:** agrupación Ahora / 90 días; barra de Deshacer; plegados.
**No me gusta:** puntos naranjas iguales en todo (no hay urgencia); sin fechas en columna; el bloque «Faltan papeles» es una tarjeta naranja metida en la `List`, con separador colgando e icono azul.
**Solución:** `List(.inset)` con `Section` «Vencido / Ahora / Próximos / Papeles»; fecha a la derecha; `.swipeActions` y menú contextual; papeles como filas normales; mismas acciones que en Hoy (un solo componente).

### Documentos
**Me gusta:** tabla completa, filtro por tipo, inspector con acciones.
**No me gusta:** el aviso de papeles ocupa el primer cuarto y empuja la tabla; miniaturas vacías; icono propio de importar distinto del «+».
**Solución:** papeles como filtro o sección de la sidebar («Faltan (6)»); vista icono/lista; inspector abierto por defecto con vista previa grande; miniaturas con `QLThumbnailGenerator` a 2x.

### Estadísticas
**Me gusta:** organizar por preguntas del coleccionista; barras en vez de tartas; advertencias de datos.
**No me gusta:** etiquetas tapadas; cifras flotando sin contenedor ni énfasis; scroll larguísimo; los enlaces abren **ventanas nuevas** (el resto de la app navega dentro); selector de periodo desplazado.
**Solución**
```swift
BarMark(x: .value("Días", item.days), y: .value("Reloj", item.name), height: .fixed(16))
// …
.chartYAxis { AxisMarks(preset: .extended, position: .leading) { _ in AxisValueLabel(horizontalSpacing: 8) } }
.frame(height: CGFloat(items.count) * 32)
```
Cabecera con valor total y `ValueChart` de cartera; rejilla de dos columnas; miniaturas en los «récords»; `router.open` en lugar de `openWindow`.

### Búsqueda
**Me gusta:** resultados agrupados (relojes, servicios, documentos) y estado sin resultados nativo.
**No me gusta:** icono de reloj genérico en vez de foto; el título y la sidebar siguen diciendo «Hoy»; sin realce de coincidencia ni teclado hacia los resultados.
**Solución:** `.searchSuggestions` con miniaturas y `.searchCompletion`, o `.navigationTitle("Resultados")` + `List(selection:)` con foco.

### Estado vacío
**Me gusta:** tres caminos claros.
**No me gusta:** reloj de pared, no de pulsera; tres «baldosas» de cristal desiguales sobre fondo plano; «+» y buscador activos sin contenido.
**Solución:** `ContentUnavailableView` con una fotografía real, un botón `.borderedProminent` «Añadir un reloj» y dos secundarios. Cuidado debería tener su propio vacío, no el de la colección (Documentos ya lo tiene).

### Hojas
**Me gusta:** `Form(.grouped)`, Cancelar/Confirmar en su sitio, deshabilitado hasta ser válido, notas explicativas, lectura de facturas en el dispositivo.
**No me gusta (comunes):** título sangrado respecto al contenido; mucho alto muerto; campos alineados a la derecha sin borde ni prompt (no se ve dónde escribir).
- **Añadir:** el catálogo es la vía rápida y parece un campo más; no hay foto; secciones plegables hechas a mano. → búsqueda arriba con resultados con foto, vista previa del elegido y `Section("Propiedad", isExpanded: $open)`.
- **Editar:** larga y en una columna. → pestañas o inspector editable.
- **Deseado:** correcta; recortar los dos párrafos de ayuda.
- **Comparar:** útil, pero sin resaltar diferencias ni mejores valores y con hueco a la derecha. → ventana propia redimensionable, cabecera fija, mejor valor en negrita.
- **Valoración:** el campo principal es invisible; mostrar el valor anterior y la diferencia en vivo; prompt «6.900».
- **Servicio:** «Leer una factura» como zona de arrastre; Coste sin campo visible.
- **Recordatorio / Uso:** sobredimensionadas. → `.presentationSizing(.fitted)`; «Uso» podría ser un `popover`.
- **Medición:** la mejor hoja. → esfera con segundero junto a la hora, botón «Sincronizar» `.glassProminent` en cápsula, admitir Espacio, cuenta atrás hacia el segundo 0.

### Ajustes y barra de menús (solo código)
**Me gusta:** `Settings` con `TabView`, textos de privacidad honestos, `MenuBarExtra` rápido.
**No me gusta:** siete pestañas para muy poco (Medición y Mercado tienen un control y un párrafo); el menú lista todos los relojes sin miniatura.
**Solución:** fusionar en General, Apariencia y privacidad, Avisos, Datos. Barra de menús con `.menuBarExtraStyle(.window)`: foto del reloj de hoy, siguiente pendiente y «Medir».

---

## 6. Prioridades

**P0 · Errores (poco esfuerzo, mucho efecto)**
1. Etiquetas del gráfico de Estadísticas.
2. Rango sin traducir y datos de ejemplo en inglés.
3. Fotos recortadas (`scaledToFit`) y marcador de posición digno; revisar por qué los Rolex no tienen foto.
4. Selector oculto en ventana mínima y columnas cortadas.
5. Unificar acciones de Hoy y Cuidado.

**P1 · Lo que cambia la percepción**
6. Sidebar completa por secciones.
7. Color de acento, una sola familia de superficies y radios, cristal solo en controles.
8. Ficha con hero fotográfico (`backgroundExtensionEffect`), cabecera compacta y pestañas siempre accesibles.
9. Hoy como portada: reloj del día, valor con gráfico, pendientes compactos.

**P2 · Nivel macOS**
10. `NavigationStack` para el detalle.
11. Inspector de reloj en galería y lista.
12. Toolbar agrupada y coherente.
13. Hojas ajustadas; Comparar como ventana.

**P3 · Deleite**
14. Mapa de calor de uso, banda de tolerancia, esfera en la medición, barra de menús en ventana.

**Criterio de aceptación:** cada pantalla con un protagonista evidente; en Hoy, galería y ficha se ve un reloj grande antes que cualquier número; todo accesible a 820×520 y correcto en claro, oscuro, «Reducir transparencia» y «Aumentar contraste».
