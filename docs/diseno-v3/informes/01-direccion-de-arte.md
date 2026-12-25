# Bezel v3 — Informe de dirección de arte

Base: las capturas actuales (ventana 1280×820 y mínima 820×572, claro y oscuro) y el código de `Theme`, `WatchImageView`, `WatchDial`, `WatchCard`, `OverviewView` y la cabecera de `WatchDetailView`. No se ha ejecutado la app ni tocado código.

## Veredicto

**Nota global: 5,5 / 10.** Está ordenada y ya tiene voz (serif en los nombres, buenas fotos de catálogo). Pero el lenguaje es un panel de control: casi todo va en una tarjeta azul marino de esquinas muy redondas, con otras tarjetas, cápsulas y segmentados dentro. Una app de coleccionista debe parecer un **catálogo de subastas bien maquetado**: la pieza grande, texto alineado, filetes, aire y muy poco color.

Los siete problemas de fondo:

1. **Contenedores en lugar de jerarquía.** «Hoy», «Cuidado», «Estadísticas», «Documentos» y la ficha son pilas de cajas del mismo peso.
2. **El reloj no manda.** En la ficha, la foto ocupa 330×390 y compite con banner, tres cajas y cuatro botones; el contenido de la pestaña empieza hacia y≈540 de 820.
3. **El azul está en todo:** fondo, tarjetas, escenario, barra de selección, botones, segmentados, enlaces, gráficas. Cuando todo es azul, el azul no señala nada.
4. **El reloj dibujado es de juguete** (bisel gordo, índices de clip-art, brazalete de bloques). En la galería, tres de siete son el dibujo y hunden las cuatro fotos buenas.
5. **Las fotos recortadas se ven rotas en oscuro.** El Speedmaster tiene huecos en el brazalete, abajo a la derecha; en claro no se aprecian. Probablemente viene del recorte de la imagen de origen (inferencia: no había caché que inspeccionar).
6. **Columnas estrechas flotando** en «Estadísticas» y «Cuidado», y medio lienzo vacío en «Deseados», «Documentos», búsqueda y listas.
7. **Incoherencias visibles:** «Hoy» dice «4 cosas por hacer», «Cuidado» «2 para hacer ahora» y la barra lateral «2»; «+3200 €» junto a «78.300 €»; «Stainless steel», «Black» y «Steel bracelet» en una interfaz en español; «Deseados» existe dos veces (barra lateral y segmentado de «Relojes»).

---

## 1. Pantalla por pantalla

### Hoy — 6/10
**Gusta:** «Hoy en la muñeca» es la mejor idea de la app; saludo y fecha dan tono; cada tarea trae su acción.
**No gusta:**
- El héroe es una caja con un degradado y, dentro, un segundo rectángulo visible alrededor de la foto (la máscara radial deja ver el escenario como un cuadrado, sobre todo en oscuro).
- Marca y modelo flotan entre dos `Spacer`, con grandes vacíos arriba y abajo.
- La tarjeta del valor tiene ~80 pt muertos entre cifra y gráfica; la gráfica no tiene ejes ni valores.
- En oscuro el lienzo de «Hoy» es gris neutro (≈#222) y el de «Cuidado» azul noche (≈#0D111E): **dos fondos distintos** (`OverviewView` no aplica `cabinetBackground()`).
- La cuarta tarea queda contra el borde inferior. En ventana mínima solo se ve el héroe y media cifra.

### Relojes, galería — 6,5/10
**Gusta:** foto primero; marca en versalitas y modelo en serif; las fotos reales son preciosas.
**No gusta:**
- Tarjeta + escenario + borde + píldora: cuatro capas por reloj.
- Las píldoras de estado tapan el brazalete (Hublot, Omega, Datejust).
- El reloj dibujado y las fotos tienen escalas distintas: no parece una colección fotografiada con el mismo criterio.
- El porcentaje en gris para pérdidas y verde para ganancias es poco legible como dato.
- No hay total ni orden visible. El «+» y el conmutador de vista flotan en el centro de la barra.
- En mínima caben dos relojes y ninguno entero con su fila siguiente.

### Relojes, lista — 4,5/10
**Gusta:** columnas útiles, referencia monoespaciada, densidad.
**No gusta:** cifras alineadas a la izquierda; ganancias y pérdidas idénticas; cebreado vacío hasta el fondo (muy feo en oscuro); miniaturas de 34 pt ilegibles; referencia del Omega truncada habiendo sitio; dos fondos de fila (gris neutro y azul) alternos.

### Ficha · cabecera y Resumen — 5/10
**Gusta:** nombre grande en serif; línea de referencia, año y calibre; «Usar hoy» como acción principal.
**No gusta:**
- Ocho bloques compiten: foto, nombre, tres botones, banner, tres cajas, segmentado, caja de especificaciones.
- El banner de servicio es un bloque marrón/beige a todo el ancho que pesa más que el nombre, y repite la acción de «Registrar…».
- «Excelente» en verde serif grita más que el valor.
- La ficha técnica es una rejilla de 4 columnas sin orden, con valores en inglés.
- «Uso» vuelca fechas largas.
- Debajo de la foto hasta el segmentado queda una columna derecha vacía.

### Ficha · Valor — 6/10
**Gusta:** gráfica ancha, línea de compra, rangos.
**No gusta:** la cabecera empuja la gráfica al pliegue (se corta «Valor de compra»); la curva suavizada inventa valores entre valoraciones; la etiqueta «Compra 6300 €» se cruza con la línea; botón de ampliar suelto sobre la gráfica; tres tipos de control en una fila.

### Ficha · Cuidado — 6,5/10
**Gusta:** «+3,7 s/día» enorme con margen de error y confianza: es la mejor composición de la app, sin caja.
**No gusta:** la lista de comprobaciones mezcla checks, puntos grises y triángulos sin lógica; texto gris de 12 pt; el botón «Iniciar sesión de medición» queda solo en la otra punta.

### Ficha · Archivos — 4/10
Una tabla con un documento y filas vacías, dentro de un marco que se corta abajo. La miniatura del PDF es un cuadrado blanco (o casi invisible en claro). Un solo documento debería verse como un objeto, no como una base de datos.

### Ficha de deseado — 6,5/10
**Gusta:** sin cajas en las cifras: respira y se lee mejor que la ficha propia.
**No gusta:** «Distancia al objetivo» cae sola en segunda fila; la actividad son 6+ filas «Datos de ejemplo»; falta el gráfico objetivo vs. mercado, que es la razón de la pantalla.

### Colección deseada — 6,5/10
**Gusta:** precio, tendencia, objetivo y barra de progreso: información con intención.
**No gusta:** la barra «casi llena» significa «aún te faltan 1.900 €» y se lee al revés; sparklines sin escala; delta en gris diminuto; dos tarjetas altas y el resto vacío; el título dice «Deseados» y la barra lateral «Colección deseada».

### Estadísticas — 4/10
**Gusta:** las preguntas («¿Qué tengo y cuánto vale?») son un hallazgo editorial.
**No gusta:** tarjetas apiladas en una columna de 850 pt; cifras pequeñas (≈15 pt), sin ninguna protagonista; «Más valioso» parte en dos líneas; el calendario de uso son bloques sin meses, días ni leyenda; ni un solo reloj en imagen. En mínima es una lista larguísima.

### Cuidado — 5,5/10
**Gusta:** agrupación «Ahora / Próximos 90 días»; miniatura + motivo + acción.
**No gusta:** tarjetas dentro de una columna estrecha; en la fila del Hublot el botón salta debajo del texto; dos botones gemelos sin prioridad («Marcar como hecha» / «Registrar servicio»); «Faltan papeles» es otra caja con otro estilo de botón.

### Medición (pantalla y sesiones) — 7/10
**Gusta:** cifra protagonista, historial de marcha claro con puntos reales, tabla de sesiones.
**No gusta:** faltan las bandas de tolerancia en la gráfica; el selector de reloj en la barra parece un filtro; etiqueta «s/día» girada.

### Documentos — 4,5/10
**Gusta:** «Faltan papeles» es útil.
**No gusta:** el aviso ocupa el mejor sitio y es más grande que los documentos; miniaturas en blanco; nombres en inglés; el resto es cebreado vacío.

### Vacío (primer arranque) — 4/10
Un reloj de pared, tres tarjetas con iconos de distinto tamaño y estilo (círculo con +, caja con flecha, destellos) y texto gris pequeño. Es la primera impresión y es genérica.

### Búsqueda — 2/10
Lista sin fotos, con un icono de reloj repetido, fondo gris distinto al resto y sin serif. Parece otra app.

### Hojas (añadir, editar, deseado) — 5/10
**Gusta:** `Form` agrupado nativo, correcto y sobrio.
**No gusta:** «Buscar en el catálogo», lo más potente, es una fila más; no hay vista previa del reloj; grupos plegados dejan un hueco enorme; «Obligatorio» alineado a la derecha, lejos de su etiqueta.

### Hojas cortas (recordatorio, servicio, valoración, uso) — 6/10
Limpias y nativas. La cabecera tiene un sangrado (≈47 pt) distinto al del contenido (≈30 pt); la de valoración no muestra el valor anterior; la de servicio obliga a hacer scroll.

### Hoja de medición — 7/10
**Gusta:** SYNC enorme, cronómetro en mono, instrucciones claras. Es el momento más «relojero».
**No gusta:** esfera genérica; la nota legal de 10 pt; podría ocupar la ventana como un instrumento.

### Comparar — 7/10
**Gusta:** la mejor tabla de la app: fotos arriba, filetes, sin cajas. **Es el patrón a extender.**
**No gusta:** no resalta diferencias; queda una columna vacía a la derecha.

### Ajustes — 7/10 · Ayuda — 6/10
Ajustes es nativo y correcto (déjese así). Ayuda es un documento de texto sin imagen ni estructura; los atajos están bien.

### Ventana mínima (conjunto) — 4,5/10
Las cajas y sus rellenos se comen el ancho: ~530 pt útiles con 48 de margen exterior y 40 de relleno de tarjeta. Nada cambia de composición, solo se apila.

---

## 2. Referencias y qué copiar de cada una

La investigación web dio poco detalle visual (la herramienta lee texto, no ve las páginas). Marco **[verificado]** lo leído hoy y **[criterio]** lo que aporto de conocimiento propio y conviene comprobar a ojo.

| Referencia | Patrón concreto a copiar |
|---|---|
| [Phillips, subasta NY080226](https://www.phillips.com/auction/NY080226/browse) | **[verificado]** Orden fijo del lote: número → marca → «Ref.» → modelo → estimación. Bezel: un único **pie de pieza** (marca, modelo, referencia, valor) en galería, héroe, comparar, búsqueda y deseados. |
| [Landmarks, Liquid Glass](https://developer.apple.com/tutorials/data/documentation/swiftui/landmarks-building-an-app-with-liquid-glass.md) y [WWDC25 323](https://developer.apple.com/videos/play/wwdc2025/323/) | **[verificado]** `backgroundExtensionEffect()`: la imagen se prolonga bajo la barra lateral. Bezel: la lámina de la ficha y de «Hoy» llega hasta el borde, sin marco. |
| [Mela, finalista ADA 2025](https://developer.apple.com/design/awards/2025/) | **[verificado]** Se premia un modo de cocinar que destaca el paso y el tiempo en su momento. Bezel: **modo medición** a pantalla completa de la ventana, solo reloj, hora y SYNC. |
| [A Collected Man](https://www.acollectedman.com/) | **[verificado]** Fichas editoriales repetidas y fotografía de estudio con criterio común. **[criterio]** Mismo encuadre y misma escala para todas las piezas. |
| [Things 3](https://www.macstories.net/reviews/things-3-beauty-and-delight-in-a-task-manager/) | **[criterio]** Tareas sin tarjetas: título de grupo, filas, filete; acción al pasar el cursor. Para «Cuidado» y «Hoy». |
| [Lugs](https://mcgst.com/2026/06/03/lugs-watch-collection-tracker-review/) | **[verificado]** Muchas fotos por reloj, «caja y papeles digital». Bezel: tira de fotos bajo la lámina y documentos como objetos en la ficha. |
| [Grand Seiko, diseño](https://www.grand-seiko.com/be-en/about/design) | **[verificado]** Superficies planas y líneas rectas. Justifica radios pequeños y filetes frente a cajas blandas. |

---

## 3. Dirección propuesta: «Catálogo»

**Idea:** cada pantalla es una página de un catálogo razonado de tu colección. Tres materiales y nada más:

- **Papel** (el lienzo): plano, sin tarjetas.
- **Lámina** (donde se posa un reloj): el único rectángulo relleno de la app.
- **Tinta**: texto, filetes y, con cuentagotas, **azul pavonado** (el de las agujas azuladas).

Regla de oro: **si no es un reloj o un control, no lleva caja.**

### 3.1 Paleta

| Token | Claro | Oscuro | Uso |
|---|---|---|---|
| `paper` | `#FBFBF9` | `#0F1013` | Lienzo de todas las pantallas |
| `paperRecessed` | `#F4F4F2` | `#16181C` | Columna secundaria, cabecera de tabla |
| `plate` | `#ECEDEF` | `#DCDEE2` | Lámina del reloj (**clara en ambos modos**) |
| `rule` | `#E1E3E6` | `#292C32` | Filetes de 1 px |
| `ruleStrong` | `#12161F` | `#F1F2F4` | Filete que abre un capítulo (1 pt) |
| `ink` | `#12161F` | `#F1F2F4` | Texto principal (17:1) |
| `ink2` | `#545B68` | `#A9AFBA` | Secundario (6,6:1 / 8,6:1) |
| `ink3` | `#6C7380` | `#868D99` | Pies y ejes (4,6:1 / 5,7:1) |
| `plateInk` | `#545B68` | `#545B68` | Texto sobre lámina (≥4,9:1) |
| `accent` | `#1F3F99` | `#93AAFF` | Acción principal, enlace, serie de datos |
| `onAccent` | `#FFFFFF` | `#0A1130` | Texto sobre azul (9,4:1 / 8,3:1) |
| `accentWash` | `#E9ECF7` | `#1B2243` | Selección y hover de fila |
| `instrument` | `#0E1B45` | `#0E1B45` | **Solo** modo medición, texto `#FFFFFF` / `#C5D0F5` |
| `overdue` | `#A8322A` | `#F08576` | Vencido |
| `soon` | `#855100` | `#E0A95C` | Pronto |
| `good` | `#2B6A3E` | `#86C79A` | Ganancia |

**Por qué el oscuro deja de ser azul marino:** el azul marino tiñe las fotos, resta valor al acento y es justo lo que no convence. Grafito neutro + azul de marca hace que el azul se vea *más*. El azul sigue siendo la marca: acción, datos, selección y el momento de medir.

**Por qué lámina clara en oscuro:** las fotos de catálogo están pensadas para fondo claro; sobre ella desaparecen los defectos de recorte y los brazaletes de acero se leen. Para que no deslumbre: nunca a sangre completa en la galería (margen generoso entre láminas) y `#DCDEE2`, no blanco. Si en pantalla resulta dura, probar `#CDD0D6` antes que volver a la lámina oscura.

### 3.2 Tipografía (solo del sistema)

| Estilo | Fuente | Tamaño / interlínea | Uso |
|---|---|---|---|
| Portada | New York Regular | 44/48 | Modelo en ficha y «Hoy» |
| Título | New York Regular | 30/36 | Título de pantalla |
| Pieza | New York Regular | 17/22 | Modelo en galería y filas |
| Capítulo | SF Pro Semibold | 13/18 | Encabezado de sección, sobre filete |
| Marca | SF Pro Semibold, tracking +1,2, mayúsculas | 10,5/14 | Marca |
| Cifra mayor | SF Pro Light, `monospacedDigit` | 40/44 | Valor, marcha |
| Cifra | SF Pro Regular, `monospacedDigit` | 20/26 | Datos de ficha |
| Cuerpo | SF Pro Regular | 13/19 | General |
| Pie | SF Pro Regular | 11,5/15 | Fechas, créditos |
| Referencia / cronómetro | SF Mono | 11,5 · 56 | Referencia, hora al medir |

New York **solo para nombres y títulos**, en peso regular (más elegante que el medium actual). Las cifras pasan a SF Pro: alinean y se comparan. Dinero siempre con separador de millares, también a cuatro cifras. Nunca se escribe un valor en inglés: material, esfera y brazalete se traducen al mostrarlos.

### 3.3 Rejilla, espacio y radios

- Márgenes de página 40 (24 en mínima); ancho máximo 1.240; 12 columnas, separación 24.
- Escala: 4 · 8 · 12 · 16 · 24 · 32 · 48 · 72. Entre capítulos 48; del filete al contenido 16; fila de lista 56.
- Radios: lámina **6**; miniatura 4; botones, segmentados y hojas, los del sistema. Se eliminan el 18 y el 22.
- Sombras: solo la de contacto del reloj sobre la lámina (`opacity 0.18, radius 14, y 10`). Ningún contenedor flota.
- Botones del sistema (`.borderedProminent` / `.glassProminent` con `tint(accent)`, `.bordered`, `.link`) en lugar de `CabinetButtonStyle`: heredan foco, teclado y accesibilidad. Una sola acción prominente por pantalla.

### 3.4 Fotos de reloj

- Proporción fija **4:5**, reloj centrado, ocupando el 86 % del alto. Normalizar la escala recortando el margen transparente antes de `scaledToFit`, para que todas las cajas se vean del mismo tamaño.
- Fondo liso `plate`, **sin degradado radial**; sombra de contacto.
- Foto propia: `scaledToFill` a sangre en la misma proporción, sin sombra. Opción posterior: levantar el sujeto con Vision (`VNGenerateForegroundInstanceMaskRequest`) para igualarla a catálogo.
- Nada se superpone a la pieza: estado y crédito van **debajo**.

### 3.5 Reloj sin foto

Se borra la ilustración en color con agujas. En su lugar, una **ficha de catálogo pendiente de fotografía**:

- Lámina con un dibujo técnico de línea (1 pt, `plateInk` al 45 %): circunferencia de caja, bisel, cuatro asas, corona y arranque de correa. **Sin agujas, sin índices, sin rellenos ni brillos.**
- En el centro, la marca en New York y la referencia en SF Mono.
- Debajo del pie: enlace «Añadir foto»; admite arrastrar una imagen encima.
- En miniatura (<64 pt): solo la inicial de la marca en New York sobre `plate`.

En el vacío inicial y en la medición, la «esfera» viva se reduce a anillo fino, 60 marcas y agujas de 1–2 pt, sin aro grueso gris.

### 3.6 Bocetos

**Hoy — la portada**
```
VIERNES 25 DE DICIEMBRE                                 [+] [Buscar]
┌───────────────────────────┐
│                           │   HOY EN LA MUÑECA
│          ▓▓▓▓▓            │   TAG HEUER
│        (  reloj  )        │   Aquaracer                (44 pt)
│          ▓▓▓▓▓            │   WBP2110.BA0627
│   lámina, 7 columnas,     │   36 días este año · −2,7 s/día
│   alto 420, al borde      │   [Medir]  Cambiar
│                           │   ─────────────────────────
│                           │   COLECCIÓN · 7 piezas
└───────────────────────────┘   78.300 €   +3.200 €  ╱╲╱ ▸
━━ Por hacer (4) ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━ Ver todo
 ▢ Submariner Date     Medición a medias              Medir
 ──────────────────────────────────────────────────────────
 ▢ Classic Fusion      Marcha +8,3 s/día              Medir
```
Sin reloj puesto: la lámina se convierte en una fila horizontal de las siete piezas («¿Qué llevas hoy?»). El recuento «por hacer» es el mismo en barra lateral, «Hoy» y «Cuidado».

**Relojes — la vitrina**
```
Relojes                            7 piezas · 78.300 € · +4,3 %
En colección  Vendidos          Ordenar: Marca ▾      [▦ ≡]
──────────────────────────────────────────────────────────
┌────────┐   ┌────────┐   ┌────────┐   ┌────────┐
│ reloj  │   │ reloj  │   │ reloj  │   │ reloj  │   4:5, solo la lámina
└────────┘   └────────┘   └────────┘   └────────┘
HUBLOT       OMEGA        ROLEX        ROLEX
Classic F.   Speedmaster  Datejust 41  GMT-Master II
4.900 €      6.900 €      9.800 €      17.800 €
● Revisar    ● Servicio en 4 sem
```
Sin tarjeta ni borde: el pie va sobre el papel, alineado a la izquierda de la lámina. Separación 24×40. El porcentaje aparece al pasar el cursor y en la lista. «Deseados» sale del segmentado: tiene su entrada en la barra lateral.

**Relojes — lista:** `Table` sin cebreado (`.alternatingRowBackgrounds(.disabled)`), filas de 56 con miniatura de 40×50, cifras a la derecha, color solo en ganancia/pérdida, fila de totales al pie.

**Ficha — el lote**
```
‹ Relojes                                      [✎] [Buscar]
┌──────────────────────┬─────────────────────────────────────┐
│                      │ OMEGA                               │
│                      │ Speedmaster Professional    (44)    │
│       reloj          │ 310.30.42.50.01.001 · 2020 · 3861   │
│    (fijo, 44 %,      │ [Usar hoy]  Medir  Registrar ▾      │
│     toda la altura)  │ ● Servicio completo en 4 semanas ›  │
│                      │ ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━ │
│                      │ 6.900 €      +3,7 s/d     24 días   │
│                      │ +600 €       Excelente    este año  │
│                      │ Resumen  Valor  Cuidado  Archivos   │
│  ▫ ▫ ▫ (fotos)       │ ─────────────────────────────────── │
│  Catálogo · Dials    │ Caja ........................ 42 mm │
│                      │ Material ..................... Acero│
└──────────────────────┴─────────────────────────────────────┘
```
La izquierda no se desplaza; la derecha sí. El contenido de la pestaña empieza hacia y≈380 en vez de 540. El aviso pasa de banner a una línea. Especificaciones en tabla de dos columnas con filetes. En ancho < 760: lámina de 260 de alto arriba y todo en una columna.
- **Valor:** línea **recta entre valoraciones reales** con puntos, compra como regla discontinua rotulada a la derecha, rango como texto `1M 6M 1A 5A Todo`.
- **Cuidado:** cifra de marcha grande, bandas de tolerancia, checks en una sola columna con un único sistema de iconos; historial de servicio como cronología.
- **Archivos:** cuadrícula de documentos como hojas (miniatura 120×160, nombre, tipo, fecha), con huecos discontinuos para «Factura» y «Garantía» que faltan.

**Cuidado — la agenda**
```
Cuidado                                     2 para ahora
━━ Ahora ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
 ▢ Submariner Date    Falta la segunda lectura        [Medir]
 ▢ Classic Fusion     La marcha ha cambiado en 90 días  Medir
━━ Próximos 90 días ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
 22 ene ▢ Speedmaster  Servicio completo   Registrar  ···
━━ Papeles ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━ 6 relojes
```
Fecha en columna fija a la izquierda; acciones siempre a la derecha; «Marcar como hecha» pasa al menú `···`.

**Colección deseada:** filas editoriales grandes (lámina 160×200 · pie de pieza · gráfico mercado con la **línea del objetivo** · «Faltan 1.900 €» en cifra grande). Sin barra de progreso ambigua.

**Estadísticas — el anuario:** ancho completo, sin cajas. Cifra mayor 78.300 € con gráfica de evolución a 12 columnas; debajo tres columnas («Más valioso», «Sube», «Baja») **con la foto**; uso como ranking de barras con miniatura y calendario con meses, días y leyenda. Capítulos separados por filete de tinta y la pregunta en New York.

**Documentos:** el archivo en cuadrícula (o tabla) primero; «Faltan papeles» como columna derecha de 260 pt, no como bloque superior.

**Medición — el instrumento:** la hoja (o la ventana) entera en `instrument`: anillo fino de 280 pt, hora en SF Mono 56, SYNC como única cápsula blanca, instrucción encima. Es el único golpe de azul pleno de la app.

**Búsqueda:** filas de 64 con miniatura, marca/modelo/referencia y valor; agrupado por Relojes, Deseados, Documentos.

**Vacío:** lámina grande a la izquierda con el dibujo técnico; a la derecha «Tu colección empieza aquí», un botón prominente «Añadir un reloj» y dos enlaces («Importar», «Ver un ejemplo»).

**Hojas:** `Form` nativo; arriba el campo de catálogo grande y, al elegir, una vista previa (lámina 120×150 + pie) que responde a «¿es este?»; cabecera alineada con el contenido.

**Comparar:** se mantiene; láminas 4:5 y en negrita solo las filas que difieren. **Ajustes:** sin cambios. **Ayuda:** capítulos con filete y atajos a dos columnas.

---

## 4. Orden de trabajo y viabilidad en SwiftUI

Todo es nativo (objetivo macOS 27). Lo no comprobado en ejecución: cómo se comporta `backgroundExtensionEffect` con una imagen centrada y cómo se ve la lámina clara en oscuro; conviene prototipar ambas antes de extender.

1. **Tokens** (`Theme`, `Spacing`, fuentes): paleta, radios, sustituir `cabinetCard` por un `Chapter` (título + filete). Aplicar `paper` a **todas** las raíces.
2. **`WatchPlate` + `PieceCaption`**: lámina 4:5, normalización de escala, nuevo placeholder (`Shape`). Usarlos en galería, héroe, filas, comparar, deseados, búsqueda.
3. **Ficha** a dos paneles (`HStack` con `ScrollView` a la derecha; `ViewThatFits` o `onGeometryChange` para el modo estrecho).
4. **Hoy** y **Relojes**.
5. **Cuidado, Deseados, Estadísticas, Documentos** sin tarjetas (`Grid`, `LazyVStack`, `Divider`, Swift Charts con `.interpolationMethod(.linear)`).
6. **Medición**, búsqueda, vacío, hojas.
7. Verificar con capturas claro/oscuro y ventana mínima; contraste y VoiceOver.

**Criterios de aceptación:** ningún rectángulo relleno que no sea lámina, control o instrumento; el reloj es lo primero que se ve en «Hoy», galería y ficha; una sola acción prominente por pantalla; mismo recuento de tareas en los tres sitios; nada en inglés; ningún reloj dibujado en color.
