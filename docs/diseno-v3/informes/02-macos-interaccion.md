# Bezel: crítica de interacción y HIG de macOS

**Base:** 46 capturas (`before/` y `before-min/`) y lectura del código de `Bezel/App` y `Bezel/Features`. No se ha lanzado la app ni se ha modificado código. «Verificado» significa verificado **leyendo el código**; lo que conviene confirmar en ejecución está marcado como ⚠️.

Rutas relativas a `Bezel/`.

## Veredicto

La piel es buena: paleta coherente, serif con carácter, fotos protagonistas y diálogos de borrado claros. Lo que falla es el **esqueleto**. La app parece un panel web dentro de una ventana Mac: la navegación tiene callejones sin salida, hay botones que no hacen lo que dicen, las barras de herramientas no tienen que ver con la pantalla y los menús no cubren la app. Cambiar otra vez colores y tarjetas no lo arreglará.

**Nota global: 5/10.** Aspecto 7,5. Funcionamiento 4,5.

---

## Prioridad Alta

### A1. El detalle de una sesión de medición no se puede abrir ⚠️
`Features/Timing/WatchTimingPanel.swift:156-181`

La tabla se crea sin `selection:` (`Table(rows, sortOrder:)`), pero usa `contextMenu(forSelectionType: UUID.self)` con `primaryAction`. Sin un binding de selección del mismo tipo, las filas no se seleccionan y la acción primaria no se dispara. El pie dice «Haz doble clic en una sesión…». `detailSession` solo se asigna en la línea 177, así que `TimingSessionDetailView` (gráfica de desvío y **borrado de mediciones erróneas**) queda inaccesible. Además el menú contextual está vacío.

```swift
@State private var selectedSession: Set<UUID> = []

Table(rows, selection: $selectedSession, sortOrder: $sessionSort) { … }
.contextMenu(forSelectionType: UUID.self) { ids in
    Button("Show Session") { show(ids, in: summary) }.disabled(ids.count != 1)
} primaryAction: { ids in show(ids, in: summary) }
```
Añadir también un botón de divulgación por fila: el doble clic no se descubre.

### A2. «Cambiar» el reloj de hoy no lo cambia
`Features/Overview/OverviewView.swift:77-80, 107, 158-177`

El menú «Cambiar» llama a `toggleToday`, que **añade** otro reloj. El héroe muestra `worn.first` por orden de marca. Con el Aquaracer puesto, elegir el Vacheron no cambia la imagen; solo aparece «y 1 reloj más».

```swift
Menu("Change") {
    Picker("Wearing today", selection: currentWristBinding) {   // set: quita el actual y pone el nuevo
        ForEach(owned) { Text($0.displayName).tag(Optional($0.id)) }
    }.pickerStyle(.inline)
    Divider()
    Menu("Also wearing") { /* los toggles actuales */ }
}
```
El héroe debe mostrar el último registrado, no el primero alfabético.

### A3. Callejones sin salida en la navegación
1. **La barra lateral parece muerta mientras se busca.** `Features/Shell/RootView.swift:205` muestra los resultados siempre que `searchText` no esté vacío, y `AppRouter.swift:68-70` no lo limpia al cambiar de sección. Se pulsa «Relojes» y la pantalla no cambia. Lo mismo pasa con «Ver estadísticas» o ⇧⌘I.
2. **En Precisión no se puede volver a Cuidado.** `AppSection.swift:41-46` ilumina «Cuidado» estando en `.timing`; como la lista la considera ya seleccionada, pulsarla no hace nada (`SidebarView.swift:46-51`). No hay botón Atrás.
3. **Pulsar la fila activa no vuelve a la raíz** con un reloj abierto (mismas líneas: la selección no cambia).
4. **Si vendes o archivas todos los relojes, los vendidos desaparecen.** `MyWatchesView.swift:63-66` sustituye la pantalla por `NoWatchesView`, sin selector «En colección / Vendido», y dice «Tu colección empieza aquí».
5. **«Deseados» vacío pierde el selector** (`DreamCollectionView.swift:39-46`).

```swift
// Sidebar: botones de navegación que funcionan aunque la fila ya esté activa
func go(to section: AppSection) { searchText = ""; openWatchID = nil; self.section = section }
```
Lo ideal es un `NavigationStack(path: $router.path)` dentro del detalle: Atrás real, ⌘[, gesto de dos dedos y vuelta al origen (incluida la búsqueda), en lugar del `openWatchID` casero. Precisión debe ser una subpágina de Cuidado dentro de esa pila.

### A4. Tres sitios cuentan «lo pendiente» de tres maneras
`OverviewView.swift:31` usa `AttentionService`; `SidebarView.swift:11` y `MaintenanceView.swift:46` usan `MaintenanceOverview`.

Se ve en las capturas: Hoy dice **4 cosas por hacer**, la barra lateral y Cuidado dicen **2**. Peor: «Ver cuidado» no lista valoraciones antiguas, relojes sin valor, sin historial ni deseados en precio (`AttentionService.swift:71-111` frente a `MaintenanceOverview.swift:72-110`). Con más de 4 elementos, los sobrantes **no se ven en ningún sitio**.

**Corrección:** un único modelo de «pendientes». Cuidado lo muestra entero (Ahora / Pronto / Datos incompletos), Hoy las 4 primeras con «Ver las N» y la insignia cuenta solo «Ahora».

### A5. Los menús actúan sobre relojes que no se ven o que no procede
`App/Navigation/AppRouter.swift:146-157`

- `selectedWatchIDs` sobrevive al cambio de sección. En Estadísticas o Documentos, «Registrar uso hoy» o «Iniciar medición» actúan sobre un reloj **invisible**.
- `.startTimingSession` (línea 150) no comprueba el estado: se puede medir un reloj **deseado**. `.addServiceRecord` y `.addReminder` también con su ficha abierta.
- «Archivar» está activo sobre relojes ya archivados o deseados; no hace nada y deselecciona.

```swift
var actionableWatch: Watch? { /* visible en pantalla (abierto o seleccionado en .myWatches) */ }
case .startTimingSession: actionableWatch?.ownershipStatus == .owned
case .archiveWatch:       actionableWatch?.ownershipStatus == .owned
```

### A6. La ventana de un reloj no tiene menús y la barra de menús no puede recuperar la principal
- `focusedSceneValue` solo se publica en `RootView.swift:46`. Con una ventana de reloj al frente, **todo** el menú Reloj, Medición y ⌘N están desactivados. Publicar un contexto de reloj también en `WatchWindowView`.
- `AppCommands.swift:14` sustituye `.newItem`: no hay «Nueva ventana» (⌥⌘N) y ⌘N queda muerto sin ventana principal.
- «Abrir Bezel» (`MenuBarContent.swift:28-30`) solo llama a `activate()`. Si la ventana está cerrada, no abre nada. ⚠️

```swift
WindowGroup(id: "main") { … }
// MenuBarContent
Button("Open Bezel") { openWindow(id: "main"); NSApp.activate() }
```

### A7. La barra de herramientas no corresponde a la pantalla
`Features/Shell/RootView.swift:267-281`

- «+» añade un reloj en Hoy, Cuidado, Estadísticas, Precisión y en la ficha. En Cuidado se espera un servicio o recordatorio. `AppAction.addMenuActions(for:)` ya lo resolvía y **no lo usa nadie** (`AppAction.swift:59`).
- En la ficha, «+ ✎» van agrupados y se leen como «añadir a este reloj». En un deseado, «✨» junto al lápiz parece una acción sobre ese reloj y crea otro.
- En la ficha no hay Vendido, Archivar, Eliminar, Restaurar ni Abrir en ventana.
- El selector Galería/Lista y los filtros quedan centrados y flotando.

**Propuesta:**

| Pantalla | Izquierda | Derecha |
|---|---|---|
| Hoy | — | Añadir ▾, búsqueda |
| Relojes | En colección / Deseados / Vendidos | Galería·Lista, Ordenar, Comparar, +, búsqueda |
| Ficha | Atrás | Usar hoy, Medir, Registrar ▾, Editar, ⋯ |
| Cuidado | — | + (recordatorio / servicio / medición) |
| Documentos | — | Filtro, Vista rápida, Importar, Inspector |

Usar `.toolbar(id:)` para que `ToolbarCommands()` permita personalizarla, `ToolbarSpacer` para separar grupos y recuperar el título nativo (`.navigationTitle` / `navigationSubtitle` en vez de `.toolbar(removing: .title)`).

### A8. «Vendido» no es vender
`WatchContextMenu.swift:46-57`, `WatchEditor.swift:32-39`, `MyWatchesView.swift:14`

- «Marcar como vendido» actúa al instante: sin confirmación, fecha, precio de venta ni deshacer. Para un coleccionista es el dato más importante.
- La pestaña «Vendido» mezcla archivados y vendidos, sin distintivo (las insignias solo salen en `.owned`, `WatchCard.swift:63`).
- Un archivado no puede marcarse como vendido.
- La ficha de un vendido no ofrece Restaurar, pero sí **«Usar hoy»** (`WatchWearSection.swift:32`: la condición `!= .owned` está al revés de lo razonable).

**Corrección:** hoja «Registrar venta…» (fecha, precio, comprador), `UndoManager` para archivar y vender, renombrar la pestaña a «Antiguos» con insignia Vendido/Archivado.

---

## Prioridad Media

**Teclado y menús**
- El menú Visualización no tiene **Hoy, Relojes, Cuidado ni Deseados** (`AppSection.swift:38`, `AppCommands.swift:54`). Asignar ⌘1–⌘6 a secciones y ⌥⌘1/2 a galería/lista.
- Sin atajos: Editar (⌘E), Eliminar (⌘⌫), Usar hoy (⌘D), Medir (⌘T), Registrar valoración. «Comparar…» está implementado (`AppRouter`, `.compareWatches`) pero **no está en ningún menú**; solo en el contextual.
- Faltan «Marcar como vendido», «Restaurar» y «Mover a mi colección» en la barra de menús.
- `isUndoEnabled` no aparece en el código: ⌘Z no deshace ningún cambio de datos.

**Galería** (`WatchGalleryView.swift`)
- Un clic abre (línea 21): no hay ⌘clic ni ⇧clic, así que desde la galería no se puede multiseleccionar ni comparar.
- ↑/↓ avanzan una tarjeta, no una fila (líneas 50-53). Sin auto-scroll a la selección. El foco está oculto.
- Propuesta (patrón Fotos/Finder): clic selecciona, doble clic o Return abre, ⌘/⇧ amplían, Espacio previsualiza. Como mínimo, respetar modificadores.

**Privacidad**
- `WatchDetailView.swift:313` aplica `.sensitive()` a **toda** la pestaña Valor: con «Ocultar valores» se desenfocan botones y selector de rango, y quedan fuera de VoiceOver. Igual con las casillas clicables de `InsightsView.swift:91`. Aplicarlo solo a las cifras.
- No hay indicador ni botón (ojo) de que los valores están ocultos.

**Cadenas sin traducir** (son `String`, no `LocalizedStringKey`; se verán en inglés)
- `DocumentImportSheet.swift:43` («N documents»)
- `WatchValueTab.swift:198` («Show All N»)
- `TimingSessionDetailView.swift:53` («Delete N measurements?») y `:94` («excluded as outlier»)
- `WatchServiceTab.swift:168` («Parts: »)

**Formularios**
- En «Coste» y «Valor de mercado» no se ve dónde escribir (capturas `sheet-service`, `sheet-valuation`). Añadir `prompt: Text("0 €")` o `.textFieldStyle(.roundedBorder)`.
- Al añadir un reloj, el valor de mercado está escondido en «Opcional» (`WatchFormView.swift:82-90`). Muchos relojes quedarán sin valor. Pasarlo a Básico o a «Compra y valor».
- Añadir reloj no ofrece foto ni «Importar de Chrono24» (solo en Archivo). La hoja de alta debería ser el único punto de entrada: Catálogo / Chrono24 / CSV / a mano.
- El buscador de catálogo no se maneja con flechas y Return.
- Cancelar o Esc descarta un formulario relleno sin preguntar (`interactiveDismissDisabled` cuando haya cambios).

**Búsqueda** (`SearchResultsView.swift`)
- Sin selección ni flechas; no hay Return para abrir.
- Un servicio o documento abre el Resumen del reloj, no ese registro.
- Los vendidos abren ventana nueva y el resto navega (línea 72-77).
- Atrás no vuelve a los resultados. Usar `.searchSuggestions` o un `List(selection:)` con `primaryAction`.

**Coherencia**
- Estadísticas abre **ventanas nuevas** al pulsar un reloj (`InsightsView.swift:158, 217-235`); Hoy y Cuidado navegan. Unificar; ventana solo con ⌘clic o menú.
- `InsightsView.swift:114` manda usar «Usar hoy en la barra de herramientas»: ese botón no existe (`WearTodayMenu` no se usa en ninguna parte).
- El selector «Deseados» duplica la fila «Colección deseada», con otro nombre, y hace saltar la selección lateral. Decidir: fila propia **o** filtro, no ambos.

**Documentos**
- La tira «Faltan papeles» está en un `safeAreaInset` sin scroll (`DocumentsView.swift:20-27`). Con «Mostrar todo» y ventana mínima se come la tabla. Ponerla en un `DisclosureGroup` con altura limitada o como filtro «Incompletos».
- Con un filtro de tipo sin resultados sale el estado vacío genérico. Mostrar «No hay facturas» con «Quitar filtro».
- El inspector no tiene botón; solo ⌥⌘I. Añadir `ToolbarItem { Button("Inspector", systemImage: "sidebar.trailing") { router.toggleInspector() } }`. ⚠️ Probar el inspector con la ventana a 820 pt: quedan unos 300 pt para la tabla.

---

## Prioridad Baja

- La tabla ordena «Reloj» por marca+modelo pero muestra el modelo arriba (`CollectionRow.swift:24`, `WatchTableView.swift:18-26`): parece desordenada. Mostrar la marca primero o separar columnas.
- Columnas numéricas sin alinear a la derecha.
- Comparar toma el orden de un `Set` (`CompareWatchesSheet.swift:14`): las columnas salen al azar. La última fila queda oculta sin indicio.
- El selector de reloj al «¿Qué llevas?» es un scroll horizontal sin barra (`OverviewView.swift:139-153`): con ratón, los últimos relojes no se alcanzan.
- La Ayuda no incluye ⇧⌘H.
- ⌘K oculto en un botón invisible (`RootView.swift:32`): quitarlo.
- Ajustes no refresca el permiso de notificaciones al volver de Ajustes del Sistema (`SettingsView.swift:125`).

---

## Pantalla por pantalla

| Pantalla | Nota | Me gusta | No me gusta |
|---|---|---|---|
| Barra lateral | 6 | Corta, insignias, Ajustes abajo | Filas muertas (A3), insignia incoherente (A4), Precisión escondida |
| Hoy | 6 | Héroe del reloj puesto, tareas con botón directo | «Cambiar» falso (A2), sparkline sin ejes, a 820 pt el valor y las tareas caen bajo el pliegue |
| Relojes, galería | 7 | Las fotos, una sola insignia por tarjeta, hover | Sin multiselección ni flechas útiles, sin ordenar |
| Relojes, lista | 7 | `Table` nativa, columnas configurables | Orden engañoso, cabecera web que roba altura |
| Deseados | 7 | Objetivo y progreso muy claros | Sin lista, selector duplicado, menú incompleto |
| Ficha: Resumen | 6 | Acciones visibles, aviso con botón, tres cifras | La cabecera ocupa toda la ventana: pestañas y contenido quedan abajo; a 820 pt casi nada |
| Ficha: Valor | 6 | Separar compra, mercado y seguro | Privacidad desenfoca controles; cinco controles apretados en una fila |
| Ficha: Cuidado | 5 | Explica el porqué del estado | Sesiones inaccesibles (A1); tres botones distintos para medir |
| Ficha: Archivos | 5 | Vista rápida, arrastrar y soltar | Especificaciones e historial completo escondidos bajo «Archivos»; tabla con filas fantasma |
| Precisión | 4 | Marcha grande y tendencia clara | Sin salida (A3), «+» añade reloj, tablas dentro de scroll |
| Cuidado | 7 | La mejor: agrupado por urgencia, con deshacer | Faltan pendientes (A4); no hay acción de añadir |
| Documentos | 6 | Tabla, falta de papeles accionable | Tira sin límite, miniaturas en blanco, inspector oculto |
| Estadísticas | 5 | Preguntas como subtítulos | Muro de tarjetas; abre ventanas; texto que apunta a un botón inexistente |
| Búsqueda | 4 | Agrupa relojes, servicios y documentos | Sin teclado, fondo distinto, atrapa la navegación |
| Vacío inicial | 7 | Tres caminos claros | Falta Chrono24; reaparece aunque haya vendidos |
| Alta y edición | 6 | Solo marca y modelo obligatorios | Valor escondido, campos invisibles, sin foto |
| Medición (SYNC) | 8 | Flujo claro, Return captura, no guarda nada vacío | Confirmación final sin Esc |
| Comparar | 6 | Limpia | Solo desde menú contextual, orden aleatorio |
| Ajustes y Ayuda | 8 | Nativos, textos honestos | Detalles menores |

---

## Plan propuesto

1. **Arreglos de una tarde:** A1, A2, limpiar la búsqueda al navegar, selector en los estados vacíos, cadenas sin traducir, texto del botón inexistente, `WearTodayButton` en vendidos.
2. **Arquitectura de navegación:** `NavigationStack` con ruta, `go(to:)`, un único «reloj accionable» para menús y barras, un único modelo de pendientes.
3. **Barras y menús:** tabla de A7, menú Visualización completo, atajos, `UndoManager`, ventana principal con `id`.
4. **Después, el diseño visual:** compactar la cabecera de la ficha (foto ≈ 240 pt, pestañas visibles sin scroll), reorganizar pestañas en Resumen (con especificaciones) / Valor / Cuidado / Archivos / Historial y añadir venta real.

**Criterio de aceptación para «funciona de verdad»:** desde cualquier pantalla, la barra lateral siempre responde; toda acción de la barra afecta a lo que se ve; todo se puede hacer con teclado y desde un menú; toda acción destructiva se puede deshacer o pide confirmación; cada contador coincide con lo que abre.
