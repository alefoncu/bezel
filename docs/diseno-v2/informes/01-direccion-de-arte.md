# Bezel — Informe de dirección de arte

Base: las capturas de `../antes/` (ventana 1280×820 pt y mínima 820×572 pt, a 2x) y consulta puntual del código. Las medidas van en pt; las tomadas de las capturas son aproximadas.

## Diagnóstico

Bezel está limpia, ordenada y es muy nativa. Ese es también el problema: **podría ser una app de facturas**. No hay una sola decisión visual que diga «relojería».

1. **Sin identidad.** Azul de sistema, SF Pro, rectángulos grises. No existe AccentColor en el catálogo de recursos.
2. **El reloj no es el protagonista.** Miniaturas de 44 pt, foto de ficha de 150 pt, correas cortadas por `scaledToFill`, y 3 de 7 relojes son un icono de Apple Watch (`watch.analog`): en una app de relojes mecánicos es el peor símbolo posible.
3. **Todo pesa lo mismo.** Tarjeta gris para avisos, métricas, documentos y colección. Nada manda.
4. **El espacio no se compone.** Filas de 1 050 pt con un nombre a la izquierda y un botón a la derecha; dos tercios de pantalla vacíos en Deseados, Hoy y Búsqueda.
5. **El color no significa nada.** El azul es navegación, acción, gráfico, enlace y selección; el naranja es punto, banner y fondo de «faltan papeles».

**Se puede conservar:** la jerarquía marca (versalitas) / modelo / referencia monoespaciada; los números grandes; la moderación general; la barra lateral de tres entradas; la frase «Hoy en la muñeca»; las hojas nativas.

---

## Pantalla por pantalla

### 1. Hoy (`today-*`, `min-today`)
**Gusta:** titular accionable, botón contextual por fila, «Hoy en la muñeca».
**No gusta:**
- Abre como una lista de tareas. Lo emocional (el reloj puesto) va tercero, con foto de 72 pt.
- Tres filas idénticas con punto naranja: alarma sin prioridad. La mitad de las miniaturas son el icono genérico.
- «Mostrar los 4» para esconder una sola fila.
- «+3200 €» en verde claro sobre #F3F3F3: contraste ≈ 2:1, ilegible en claro.
- En claro, tarjetas #F3F3F3 sobre blanco: se ve como un wireframe.
- Mitad inferior vacía; en ventana mínima el valor de la colección queda cortado.

**Arreglo:**
- Héroe arriba, altura 300 pt, radio 12: a la izquierda escenario con el reloj de hoy (foto a 260 pt de alto, sin recorte); a la derecha «HOY EN LA MUÑECA» (11 pt semibold, tracking 1,2), marca, modelo en serif 34 pt, fecha y «Cambiar».
- Debajo, dos columnas 58/42 con 32 pt de separación: **Pendiente** (filas de 56 pt, sin tarjeta, separadas por filete de 1 pt, todas visibles hasta 5) y **Colección** (valor en serif 40 pt, variación, sparkline de 12 meses de 64 pt de alto y tira de 7 miniaturas).
- Sin punto naranja por defecto: solo para lo vencido; lo demás lleva la fecha en tinta secundaria.
- En ventana mínima: héroe de 200 pt y el valor visible sin hacer scroll.

### 2. Galería de relojes (`watches-*`, `min-watches`)
**Gusta:** es la mejor pantalla. Foto primero, tipografía ordenada, fotos recortadas que funcionan en claro y oscuro.
**No gusta:**
- Fotos de 177 pt de lado con correas cortadas arriba y abajo.
- Placeholders: tres losas grises iguales juntas; parecen un fallo de carga.
- `lineLimit(2, reservesSpace:)` deja un hueco de una línea entre modelo y referencia.
- «-27,9 %  +8,3 s/día» en gris 11 pt, sin etiqueta: dos magnitudes distintas pegadas.
- «4900 €» junto a «17.800 €»: parece incoherente.
- Rejilla 5+2 sin total ni agrupación.
- En ventana mínima el selector se esconde tras «»».

**Arreglo:**
- Escenario 4:5, `scaledToFit`, margen interior 8 %; radio 10; separación 20 (columnas) × 32 (filas); ancho mínimo 200 pt (4 columnas a 1280, no 5).
- Bajo la foto: marca 10 pt semibold tracking 1,1; modelo serif 17 pt en 1 línea; referencia 11 pt mono en tinta terciaria; valor 15 pt medium tabular con la variación alineada a la derecha, coloreada. La marcha pasa a hover o a la vista lista.
- Cabecera de contenido: «7 relojes · 78.300 € · +4,3 %».
- Forzar separador de millares en toda cifra monetaria.
- Placeholder dibujado (ver «Huecos sin foto»).

### 3. Lista (`list-dark`)
**Gusta:** densidad correcta, columnas útiles.
**No gusta:** es una hoja de cálculo: cebreado hasta el fondo, sin fotos, última columna cortada («el añ…»), referencia truncada por el centro, ganancias y pérdidas del mismo color, números alineados a la izquierda.
**Arreglo:** fila de 52 pt con miniatura de 40 pt; números a la derecha, tabulares; signo coloreado solo en Ganancia/Pérdida; sin cebreado (`.alternatingRowBackgrounds(.disabled)`), filete de 1 pt; fusionar Referencia bajo el nombre; ocultar Año y Precio de compra al estrecharse; fila de totales.

### 4. Ficha: cabecera y resumen (`detail-overview-*`, `detail-care`, `detail-files`)
**Gusta:** nombre grande, referencia mono, «Usar hoy» como acción principal, tres métricas claras.
**No gusta:**
- La cabecera + banner + 3 tarjetas ocupan ~710 pt de 820: **las pestañas y su contenido quedan por debajo del pliegue** y son lo que cambia.
- Foto de 150 pt, recortada y tapada por la etiqueta azul «Foto de catálogo · Dials». La pieza es un sello.
- Título repetido en la barra (con referencia) y en la ficha; en mínima se trunca.
- Banner de servicio a todo el ancho, marrón en oscuro: pesa más que el reloj.
- «Excelente» en verde a 24 pt grita más que el valor.
- «Uso» es un volcado de fechas largas («martes, 8 de diciembre de 2026») con filetes a 1 000 pt.
- La pantalla es la misma en las cuatro pestañas: al cambiar parece que no pasa nada.

**Arreglo:**
- Héroe de dos columnas: escenario 360×420 pt, `scaledToFit`; columna derecha con marca, modelo serif 40 pt, referencia 13 pt mono, «2020 · Calibre 3861», acciones, y debajo las tres métricas **sin tarjetas**, separadas por filetes verticales (valor serif 28 pt).
- Aviso de servicio: una línea de 32 pt bajo las acciones, icono ámbar + texto + enlace «Registrar».
- Crédito de foto: 10 pt terciario **debajo** del escenario, junto al menú «Foto».
- Barra de título solo «Speedmaster Professional».
- Pestañas tipo texto con subrayado de 2 pt en el acento, fijas al hacer scroll.
- Uso: mapa de calor de 52 semanas (celdas 10 pt, separación 3 pt, radio 2) en lugar de la lista.

### 5. Ficha: Valor (`detail-value-*`)
**Gusta:** gráfico ancho, línea de compra, rangos.
**No gusta:** curva suavizada que inventa oscilaciones entre puntos; azul Bolsa; cinco controles + dos botones en una línea; botón de ampliar flotando sobre el eje; etiqueta «Compra 6300 €» pisada por la curva; «1 M/6 M» y en otra pestaña «7D/30D/ALL» sin traducir.
**Arreglo:** interpolación `.monotone` o lineal; línea 1,5 pt en el acento, relleno degradado 14 % → 0 %; rejilla solo horizontal al 8 %; punto final de 6 pt con la cifra; etiqueta de compra a la derecha; altura 280 pt; acciones de actualizar/registrar fuera de la fila de rangos; rangos «1 M · 6 M · 1 A · Todo» unificados.

### 6. Ficha: Cuidado y Medición (`detail-care-*`, `timing-dark`)
**Gusta:** «+3,7 s/día» enorme es el momento más relojero de la app; la lista de razones es honesta; el gráfico de marcha se entiende.
**No gusta:** viñetas de tres tipos (✓, ●, ▲) desalineadas; botón azul perdido a la derecha; «ALL» sin traducir; eje «s/día» girado; en `timing` la cabecera no tiene foto.
**Arreglo:** cifra en serif/tabular 56 pt con una **escala de tolerancia** horizontal (−15 … +15 s/día, banda ±6 resaltada, aguja en +3,7): el gráfico firma de Bezel. Razones en 13 pt con un único estilo de icono. Banda de tolerancia sombreada en el historial. Miniatura 64 pt en la cabecera de Medición.

### 7. Archivos y Documentos (`detail-files`, `documents-dark`)
**Gusta:** tipos con icono, aviso de papeles que faltan.
**No gusta:** miniaturas como cuadrados blancos vacíos; tabla con filas fantasma hasta el fondo; el aviso ocupa 170 pt antes de llegar a los documentos; nombres en inglés (datos de ejemplo); en la ficha, tabla embebida con scroll propio.
**Arreglo:** cuadrícula de «papeles» 120×156 pt, radio 4, con previsualización real y sombra suave, agrupada por reloj; huecos con borde discontinuo «Factura» / «Garantía» (el aviso se convierte en el propio contenido). Alternativa lista: sin cebreado ni filas vacías.

### 8. Deseados (`dream-*`)
**Gusta:** fotos grandes, objetivo y distancia: aquí ya hay deseo.
**No gusta:** recorte 4:3 que decapita brazaletes; sparkline azul sin escala ni objetivo; «Objetivo» en 11 pt gris; dos tarjetas y media pantalla vacía.
**Arreglo:** escenario 4:5 sin recorte; sustituir sparkline por **barra de distancia al objetivo** de 4 pt (actual vs. objetivo) y la cifra «a 600 €» en 15 pt; con ≤3 relojes, tarjetas horizontales a todo el ancho (foto 300 pt + datos + histórico).

### 9. Ficha de deseado (`detail-dream-dark`)
**Gusta:** cuatro métricas limpias.
**No gusta:** «600 € por encima del objetivo…» truncado con 500 pt libres; seis filas idénticas con «Datos de ejemplo (no es un valor real)».
**Arreglo:** mismo héroe que la ficha propia; gráfico de precio con línea de objetivo en «Resumen»; historial compacto con el aviso de ejemplo una sola vez.

### 10. Cuidado (`care-*`, `min-care`)
**Gusta:** «Ahora» / «Próximos 90 días» es la mejor arquitectura de la app.
**No gusta:** miniaturas de 36 pt; punto naranja en todo; bloque marrón/melocotón de papeles con icono azul; filete suelto bajo él; frases largas sin jerarquía.
**Arreglo:** columna máxima 760 pt centrada; miniatura 56 pt; título serif 15 pt + una línea de motivo (máx. 2); fecha a la derecha; botón solo en hover salvo en «Ahora»; papeles como sección normal con cabecera, sin fondo de color.

### 11. Estadísticas (`insights-dark`)
**Gusta:** preguntas como subtítulos («¿Qué me pongo de verdad?»).
**No gusta:**
- **Fallo visible:** las etiquetas del gráfico de barras quedan atravesadas por las barras y las líneas de rejilla.
- Muro de cifras 17 pt todas iguales; «Vacheron Constantin Overseas» centrado y partido; nombres en azul como enlaces web; no hay ni una foto.

**Arreglo:** cifra principal 78.300 € en serif 48 pt y el resto 17 pt; barras propias en `HStack` (miniatura 28 pt + nombre en columna de 220 pt + barra 8 pt radio 4 + valor); destacados como tres mini-retratos con foto; nombres en tinta principal con chevron en hover; columna máx. 880 pt.

### 12. Búsqueda (`search-dark`)
**No gusta:** iconos de reloj de pared idénticos, sin foto ni valor; página vacía.
**Arreglo:** filas de 56 pt con miniatura 44, marca/modelo, referencia con coincidencia resaltada y valor a la derecha; columna máx. 760 pt.

### 13. Estado vacío (`empty-dark`)
**Gusta:** reloj dibujado con hora real: es la única pieza con alma.
**No gusta:** tres tarjetas de cristal grises que parecen deshabilitadas; iconos dispares con alturas de texto desalineadas; las «destellos» genéricos.
**Arreglo:** reloj a 140 pt con índices en champán y segundero continuo; título serif 28 pt; un botón principal «Añadir un reloj» y dos enlaces secundarios.

### 14. Hojas (`sheet-*`)
**Gusta:** formularios nativos, textos de ayuda honestos, progresividad. **SYNC** con hora monoespaciada es excelente. **Comparar** está bien compuesta.
**No gusta:**
- Todas son `Form` genérico sin foto del reloj; grupos gris sobre gris.
- «Nuevo reloj»: «Buscar en el catálogo», la vía rápida, es un campo más; 250 pt de vacío.
- «Registrar valoración»: la cifra, único dato importante, es un cursor invisible.
- Hojas cortas con aire muerto abajo. SYNC: botón rectángulo azul de web.
- Comparar no marca diferencias ni mejor valor.

**Arreglo:** cabecera común de 64 pt (miniatura 40 + título serif 17 + reloj); altura ajustada al contenido; catálogo como buscador de 36 pt con resultados visuales; cifra de valoración en 32 pt centrada; SYNC como **pulsador circular de 140 pt** con aro y segundero; en Comparar, fotos 4:5 y valor destacado en semibold.

---

## Huecos sin foto
Nunca un SF Symbol. `DialPlaceholder`: esfera dibujada (aro, 12 índices, agujas fijas a 10:10) al 55 % del escenario, trazo 1 pt en tinta terciaria, con la inicial o marca en serif 12 pt bajo las 12. Variantes por tipo (cronógrafo con 3 subesferas, buceo con bisel). En escenarios ≥ 200 pt, enlace «Añadir foto». En miniaturas ≤ 56 pt, solo monograma serif (R, O, H).

---

## Lenguaje visual propuesto: «Vitrina»

Idea: un estuche de relojero. Fondo callado y cálido, la pieza iluminada, tipografía de manufactura, un solo metal como acento.

### Color (crear en Assets con variantes claro/oscuro)
| Token | Oscuro | Claro | Uso |
|---|---|---|---|
| canvas | `#111110` | `#F6F4EF` | fondo |
| surface | `#1A1A18` | `#FFFFFF` | paneles, hojas |
| stage | radial `#2A2926` → `#181816` | radial `#FFFFFF` → `#ECE9E2` | solo tras relojes |
| hairline | blanco 9 % | `#E3DFD6` | filetes |
| ink | `#F2EEE6` | `#1B1A17` | texto |
| ink2 | `#ABA69C` | `#5F5B53` | secundario |
| ink3 | `#8A867D` | `#716C65` | referencia, crédito |
| accent (latón) | `#C9A86A` | `#7E5F26` | acción, selección, gráfico |
| positive | `#85B88E` | `#2E6B45` | ganancias, correcto |
| warning | `#DDA15E` | `#8F5310` | solo vencido / atención |
| negative | `#E08476` | `#A33A2D` | pérdidas, error |

Los pares de texto principales superan AA sobre su fondo (acento: 7,7:1 oscuro sobre surface, 5,4:1 claro sobre canvas). Texto sobre botón de latón: `#1A1A18` en oscuro, blanco en claro. Nota: el acento de sistema elegido por el usuario puede imponerse en controles nativos; aplicar `.tint` explícito y colores propios en gráficos y selección.

### Tipografía (todo del sistema, sin fuentes externas)
| Rol | Fuente |
|---|---|
| Display (modelo en ficha) | New York (`design: .serif`) 40 / regular |
| Cifra principal | New York 40–56 / regular, `monospacedDigit` |
| Título de sección | New York 22 / medium |
| Modelo en tarjeta | New York 17 / medium |
| Cuerpo | SF Pro 13 / regular |
| Sobretítulo (marca, etiquetas) | SF Pro 10–11 / semibold, mayúsculas, tracking 1,1 |
| Referencia y tiempo | SF Mono 11–13 / regular |

Regla: serif para nombres y cifras protagonistas; nunca en botones, tablas ni formularios.

### Forma, superficie y espacio
- Radios: 4 (documentos, barras), 8 (controles, miniaturas), 12 (escenarios, paneles). Cápsula solo en botones de acción.
- Separar con espacio y filetes; tarjeta solo si agrupa algo pulsable. Liquid Glass solo en toolbar y barra lateral, no en tarjetas.
- Sombra solo bajo la pieza: elipse de contacto, negro 35 % (oscuro) / 12 % (claro), blur 14.
- Escala: 4·8·12·16·24·32·48·64. Margen de página 32. Columna de lectura 760; paneles 1 120, centrados.
- Movimiento: 200 ms suave en hover (escala 1,015); el segundero es la única animación continua.

---

## Las 10 mejoras de mayor impacto (por orden)

1. **Sistema de color y tipografía** (`Theme.swift` + Assets): latón, lienzo cálido, New York. Cambia la app entera con poco código.
2. **`WatchStage`**: escenario con degradado, `scaledToFit`, sombra de contacto; en galería, ficha, deseados, comparar. Fin de las correas cortadas.
3. **Placeholder de esfera dibujada** en vez de `watch.analog`.
4. **Héroe de ficha** con foto de 360×420 pt, métricas integradas y aviso de una línea; pestañas visibles sin scroll.
5. **Hoy como portada**: el reloj de la muñeca en grande y la colección; pendientes debajo.
6. **Galería editorial**: 4:5, 4 columnas, jerarquía limpia, total de colección.
7. **Arreglar el gráfico de Estadísticas** (solapado) y unificar estilo de gráficos, rangos traducidos, sin suavizado engañoso.
8. **Quitar tarjetas grises y bloques de color**: filetes, columnas con ancho máximo, ámbar solo para lo vencido.
9. **Tablas y listas** (relojes, documentos, búsqueda): miniaturas, sin cebreado, números a la derecha, sin columnas cortadas.
10. **Momentos firma**: escala de tolerancia de marcha, pulsador SYNC circular, mapa de uso anual.

Las mejoras 1–3 son la base y conviene hacerlas antes de rediseñar pantallas.
