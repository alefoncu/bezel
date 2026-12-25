# Informe 04 · El coleccionista exigente

**Perfil:** 25 relojes (con idea de llegar a 100), compro y vendo, aseguro la colección y mido la marcha a menudo.
**Base:** las capturas de `before/small` (claro y oscuro) y el código de `Bezel/`. No he lanzado la app. Las capturas tienen 7 relojes: lo que digo sobre 25–100 sale de leer el código, no de haberlo visto. Menú de barra, widgets, PDF, CSV, vista «Vendido», importaciones y pestaña de fotos no tienen captura y los juzgo solo por código.

---

## 0. Veredicto

Bezel es una **vitrina bonita y un registro honesto**, pero todavía no es la **herramienta de trabajo** de alguien con muchos relojes. Enseña muy bien un reloj; no me deja gobernar veinticinco.

Lo que de verdad me gusta: las fotos sobre fondo iluminado, la tipografía con serifa, que nunca invente cifras (monedas sin convertir, «no es un precio de venta»), que separe compra, mercado y seguro, y «Ocultar valores».

### Los diez problemas, por orden

| # | Problema | Gravedad |
|---|---|---|
| 1 | **Vender no existe.** «Marcar como vendido» solo cambia el estado: sin precio, fecha, comprador ni gastos. | Crítica |
| 2 | **El informe del seguro no basta** para reclamar: faltan fotos propias, fecha de compra, estado, set, justificantes y fecha de la valoración. | Crítica |
| 3 | El **valor asegurado está escondido** y nada avisa si voy infraasegurado. | Crítica |
| 4 | **Galería sin ordenar ni filtrar**; tabla sin filtros ni totales. | Alta |
| 5 | **Medir 25 relojes es de uno en uno**: no hay ronda de medición ni tabla de marchas de la colección. | Alta |
| 6 | **Selectores planos** (menú de barra, «Cambiar», Comparar, Medición, Importar) que con 100 relojes son inmanejables. | Alta |
| 7 | La **ficha gasta una pantalla en cabecera**; el contenido de las pestañas empieza abajo del todo. | Alta |
| 8 | **Estadísticas** es una columna larga de tarjetas con mucho aire y pocas respuestas. | Media |
| 9 | Los **contadores no cuadran** (barra lateral 2, Hoy «4 cosas», Cuidado «2 cosas ahora»). | Media |
| 10 | **«Faltan papeles»** se come la cabecera de Documentos y repite bloque en Cuidado. | Media |

---

## 1. Hoy (`today-*`)

**Me gusta.** El héroe «Hoy en la muñeca»; la cifra grande de la colección; que cada tarea traiga su botón.

**No me gusta.**
- El héroe ocupa media pantalla para decir nombre, «36 días este año» y «-2,7 s/día».
- La curva de valor no tiene eje, ni mínimo/máximo, ni variación del periodo. Sube un escalón al final y no sé cuánto es.
- «+3200 € desde la compra» junto a «78.300 €»: el separador de millares no es coherente (pasa en toda la app: «4900 €», «-2130 €»). Forzar la agrupación.
- «4 cosas por hacer» aquí, «2» en la barra lateral y en Cuidado. Me hace desconfiar.
- Solo 4 tareas, sin decir cuántas quedan fuera de cada tipo.

**Falta.** Variación a 30 días y 12 meses; 2–3 mayores subidas y bajadas; deseados que se acercan al objetivo en un sitio fijo; total asegurado frente a valor; «lleva mucho sin ponérselo».
**Sobra.** La mitad de la altura del héroe.

**25–100.** «¿Qué llevas puesto?» es una fila horizontal con **todos** los relojes, y «Cambiar» un menú plano con todos (`OverviewView.chooser`, `wearMenu`). Con 100 no se usa.

**Propuesta.** Héroe compacto (~200 pt). Debajo, fila de 4 indicadores: Valor · Variación 12 m · Asegurado (con brecha) · Pendientes. Luego dos columnas: «Por hacer» (agrupado por tipo, con recuento) y «Movimientos de mercado». El selector de reloj: popover con buscador, miniaturas y «recientes» / «sugeridos (hace más que no los usas)».

---

## 2. Relojes · galería (`watches-*`)

**Me gusta.** Es lo mejor de la app. Tarjetas limpias, una sola etiqueta de estado, valor y porcentaje.

**No me gusta.**
- **No se puede ordenar ni filtrar.** El orden es fijo, marca y modelo (`WatchGalleryView`).
- Conviven fotos reales y esferas dibujadas; parece que faltan cosas.
- No distingo foto mía de foto de catálogo (`WatchImageView` cae a la de catálogo y solo la ficha lo dice).
- Las pérdidas van en gris y las ganancias en verde: cuesta ver lo que cae.

**Falta.** Referencia en la tarjeta (con tres Rolex es lo que distingue); agrupar por marca; filtros (marca, estado, sin seguro, sin papeles, sin medir).

**25–100.** A ~210–300 pt por tarjeta caben unas 8 en pantalla: 100 relojes son 12–13 pantallas sin índice ni secciones.

**Propuesta.** Barra bajo el título: Ordenar (valor, variación, marca, último uso, marcha, fecha de compra) · Agrupar (marca, ninguna, caja/ubicación) · chips de filtro. Deslizador de tamaño de miniatura (como Fotos), con un modo denso de 6–8 columnas. Total visible del filtro: «8 relojes · 41.200 €».

## 3. Relojes · lista (`list-*`)

**Me gusta.** Tabla nativa, columnas configurables, selección múltiple, menú contextual completo. Es la vista en la que yo viviría.

**No me gusta.**
- La referencia del Speedmaster sale truncada por el medio («310.30.4…50.01.001») con la mitad de la tabla vacía.
- «Ganancia/Pérdida» mezcla dos cifras en una columna, sin alinear ni color.
- Números alineados a la izquierda.
- En oscuro, las filas vacías rayadas parecen contenido cargando.

**Falta.** Columnas: Asegurado, N.º de serie, Estado, Caja/Papeles, Fecha de compra, Comprado a, Próximo servicio, Fecha de valoración. **Fila de totales.** Filtros. Edición en bloque (valor asegurado, etiqueta). «Exportar selección».

**Propuesta.** Números a la derecha; Δ € y Δ % en columnas separadas; pie fijo «25 relojes · compra X · valor Y · asegurado Z»; vistas guardadas («Para vender», «Sin asegurar»); inspector lateral opcional al seleccionar.

## 4. Vendido / archivado (solo código)

**Grave.** La vista reutiliza las de propios: un reloj vendido sigue mostrando «Valor actual» y ganancia latente contra la compra (`MyWatchesView`, `CollectionRow`). El CSV resumen exporta esa ganancia ficticia para vendidos. No hay campo de precio de venta en el modelo. «Marcar como vendido» está solo en el menú contextual (ni en la ficha ni en el menú «Reloj») y no pide datos.

**Propuesta.**
- Hoja **«Vender»**: fecha, precio, moneda, comprador/canal, comisión, envío; adjuntar contrato. Resultado realizado = venta − (compra + gastos + servicios).
- Vista «Vendidos» propia: comprado, vendido, días en cartera, resultado € y %, totales por año.
- Estadísticas: **latente** y **realizado** separados.
- El modelo ya tiene `PurchaseRecord.additionalCosts` sin ningún campo en el formulario: exponerlo.

## 5. Deseados (`dream-*`)

**Me gusta.** Precio, tendencia, objetivo y distancia en una tarjeta. Ordenar por cercanía. No es un escaparate de anuncios.

**No me gusta.**
- La barra de progreso llena al 89–91 % sugiere «casi», cuando faltan 1900 € (es `objetivo / valor`, nunca puede estar baja).
- La curva no tiene escala ni marca el objetivo.
- El cambio «-2130 € (-9,1 %)», que es buena noticia para un comprador, va en gris diminuto.
- El título dice «Deseados» y la barra lateral «Colección deseada».

**Falta.** Prioridad (existe `DreamPriority` en el modelo), presupuesto total de la lista, fecha del último precio, «qué podría vender para pagarlo».

**25–100.** Tarjetas de 250–340 pt: con 30 deseados, mucho desplazamiento y no hay lista.

**Propuesta.** Vista lista con: precio, objetivo, distancia, tendencia 90 d, prioridad. Sparkline con línea de objetivo. Sustituir la barra por «faltan 1900 € · bajando 2 %/mes».

## 6. Ficha del reloj · cabecera (`detail-*`)

**Me gusta.** Foto grande, aviso único con su botón, tres cifras que responden a tres preguntas.

**No me gusta.** Foto de 390 pt de alto en todas las pestañas: en Valor, Cuidado y Archivos la mitad de la ventana repite lo mismo y el gráfico o la tabla empiezan abajo. Hueco muerto bajo las tres cifras. Aviso y tarjeta «Precisión Excelente» conviven sin jerarquía.

**Falta.** En cabecera: **número de serie** (con ocultación), valor asegurado, precio y fecha de compra, set (caja/papeles). Flechas anterior/siguiente para recorrer la colección. «Vender…» y «Exportar ficha (PDF)».

**Propuesta.** Cabecera completa solo en Resumen; en las otras pestañas, cabecera plegada (miniatura 64 pt, nombre, referencia, tres cifras en línea) con las pestañas fijas.

### 6.1 Resumen
Las especificaciones son solo seis; la referencia, serie, compra y set están enterrados en **Archivos › Especificaciones**, que es el último sitio donde las buscaría. «Uso» con fechas largas en lista gasta mucho. **Propuesta:** Resumen = dos columnas: «Pasaporte» completo (identidad, técnica, compra, set) y «Actividad + notas»; el uso como mini calendario.

### 6.2 Valor
**Me gusta:** la línea «Compra 6300 €», los rangos, la procedencia del dato y la separación compra/mercado/seguro.
**No:** el rótulo «Compra» se pisa con la curva; la línea suavizada insinúa datos que no hay; compra, mercado y seguro van apilados bajo el gráfico y no se comparan de un vistazo; «Actualizar precio» y «Registrar valoración» compiten con los rangos.
**Falta:** tabla resumen Compra | Gastos | Servicios | Mercado | Asegurado; coste total de propiedad; rentabilidad anualizada; fuente por punto en el gráfico (manual, Dials, Chrono24); número de anuncios o rango, si la fuente lo da.
**Propuesta:** esa franja de 5 cifras encima del gráfico; puntos visibles y línea recta.

### 6.3 Cuidado
**Me gusta:** la marcha grande con incertidumbre y confianza, y las razones explicadas.
**No:** «Excelente» para +3,7 s/día y umbral fijo de ±6/±15 igual para todos (`WatchHealthService`): un METAS y un vintage no se juzgan igual. El Hublot dice «dentro de ±15» y a la vez «Atención». Hay dos listas de razones que pueden solaparse (lista suelta y `HealthReasonsView`).
**Falta:** tolerancia objetivo por reloj (COSC, METAS, manual), coste acumulado de servicio, último servicio y próximo en la parte alta, posición en el gráfico.
**Propuesta:** dos subbloques claros, «Precisión» y «Servicio», con banda de tolerancia sombreada en el gráfico.

### 6.4 Archivos (`detail-files-*`)
**No:** tabla de altura fija con filas vacías para un documento; mezcla documentos, fotos, especificaciones e historial.
**Falta:** lista de comprobación del expediente: factura, garantía, tasación, foto de serie, foto de esfera/fondo/brazalete. **Propuesta:** «Expediente» con casillas y miniaturas grandes; fotos en la primera posición; especificaciones e historial fuera (a Resumen).

### 6.5 Ficha de un deseado (`detail-dream-*`)
La «Actividad reciente» son seis líneas de «Valor estimado»: ruido. Poner gráfico con objetivo directamente en Resumen.

## 7. Comparar (`sheet-compare-dark`)

**Me gusta.** Rejilla clara, hasta cinco, fotos arriba.
**No me gusta.** Es un modal; no resalta diferencias; el selector es un menú plano; gasta media hoja en aire. «Ganancia/Pérdida» solo en % y «Valor» sin fecha.
**Falta.** Asegurado, coste por uso, marcha media y estabilidad, estado, caja/papeles, último servicio, curva de valor superpuesta, material y correa, medida de asa a asa. Comparar con un deseado (el selector solo ofrece propios).
**Propuesta.** Ventana, no hoja; secciones (Dinero / Técnica / Uso / Precisión); destacar la mejor celda; interruptor «solo diferencias»; selector con buscador; exportar.

## 8. Medición

### 8.1 Pantalla (`timing-*`)
**Me gusta.** Gráfico de historial, tabla de sesiones, promedios y posiciones (cosa rara y buena).
**No me gusta.** No está en la barra lateral: se llega desde Cuidado o el menú. El reloj se elige en un desplegable plano de la barra. Posiciones y promedios plegados. «Historial de mediciones» repite la información de las sesiones.
**Falta.** La visión de conjunto: marcha, fecha de la última medida y tendencia de **todos** mis relojes. Hay en el código una `MaintenanceRow` ordenable que ninguna pantalla usa (solo un test de rendimiento).
**Propuesta.** Sección «Precisión» con lista maestra a la izquierda (buscador, marcha, fecha, tendencia, sesión abierta) y detalle a la derecha.

### 8.2 Hoja SYNC (`sheet-timing-dark`)
**Me gusta.** Clarísima, reloj de referencia grande, honesta sobre el error humano, Intro dispara.
**No me gusta.** Solo admite las 12; la esfera dibujada no ayuda a la precisión; no muestra lectura anterior ni tiempo transcurrido.
**Falta.** Sincronizar en 0/15/30/45; cuenta atrás con sonido; aviso si han pasado menos de unas horas; **ronda de medición**.
**Propuesta (la que más valoraría):** «Ronda»: elijo los 6 relojes que están en el cargador, un solo reloj de referencia, Espacio marca y pasa al siguiente; al final, resumen con marchas.

## 9. Cuidado (`care-*`)

**Me gusta.** «Ahora» y «Próximos 90 días», botón por fila, deshacer.
**No me gusta.** La segunda fila de «Ahora» descoloca el botón debajo del texto; filas altas; «Faltan papeles» no es cuidado; columna de 900 pt con márgenes enormes.
**Falta.** Fecha exacta (no «el próximo mes»), taller, coste estimado, **relojes que están ahora en el taller** (enviado / presupuesto / devuelto), gasto anual en servicio, garantías que vencen.
**25–100.** Las listas «sin historial» y «al día» son desplegables planos; con 60 en «sin historial» es un muro.
**Propuesta.** Tabla compacta agrupada por urgencia, con selección múltiple («marcar hecho», «enviar juntos al taller») y una vista calendario de 12 meses con coste previsto.

## 10. Estadísticas (`insights-*`)

**Me gusta.** Cada bloque responde una pregunta; los avisos de lo que se excluye; el calendario de uso.
**No me gusta.** Mucho aire: en la primera pantalla solo veo 8 cifras. Colección sin evolución temporal. «Más valioso / mayor subida / mayor bajada» son un único nombre cada uno. El calendario, sin meses ni leyenda. Barras de marca y movimiento a todo lo ancho.
**Falta.** Curva de valor total frente a capital invertido; realizado; seguro; gasto en servicios; compras y ventas por año; concentración (top 5 = X %); ranking completo de revalorización; relojes que no me pongo (candidatos a vender); coste por uso ordenable.
**25–100.** Reparto de uso y «coste por uso» listan **todos** los relojes (`usageSection`, `costPerWear`): con 100, cientos de filas antes de llegar a Precisión.
**Propuesta.** Pestañas Dinero · Uso · Precisión; rejilla de 2–3 columnas; rankings top 5 con «ver todo» que abre la tabla ya ordenada.

## 11. Documentos (`documents-*`)

**Me gusta.** Tabla con tipo, reloj, fecha; arrastrar y soltar; vista rápida con Espacio; inspector.
**No me gusta.** El bloque de faltantes manda sobre los documentos; miniaturas en blanco ilegibles; nombres en inglés son de los datos de ejemplo, pero «13 kB» no aporta.
**Falta.** Importe, emisor y caducidad; agrupar por reloj; filtrar por reloj o año; «exportar expediente» (ZIP o PDF combinado).
**25–100.** 100 relojes = «Faltan papeles en 90 relojes», y «Mostrar todo» los despliega encima de la tabla, fuera de todo desplazamiento (`safeAreaInset`). Riesgo serio de tapar la tabla.
**Propuesta.** Faltantes como filtro/pestaña («Pendientes · 12») con una matriz reloj × documento (✓/—), pulsar un hueco importa ahí.

## 12. Seguro y exportaciones (código: `CollectionPDF`, `ReportBuilder`)

**Me gusta.** PDF con foto, serie, totales por moneda sin convertir, sin ganancias, pie honesto. CSV bien hecho (ISO, protegido contra fórmulas).

**No me gusta / falta.**
- Sin titular, póliza, aseguradora ni fecha de las valoraciones.
- Sin fecha ni lugar de compra, estado, caja/papeles, material/diámetro (el CSV tiene parte; el PDF, no).
- Una sola miniatura de 36 pt. Solo usa fotos propias: un reloj con foto de catálogo sale como **cuadro gris** y nadie me avisa antes. (No usar la de catálogo como prueba es correcto; avisar es obligatorio.)
- Sin anexo de facturas ni tasaciones; sin «página X de Y».
- El total «asegurado» suma solo los que lo tienen; conviene decir además cuánto valen los no asegurados.
- Se exporta toda la colección o nada: no hay selección ni ficha individual.
- Todo escondido en Archivo › Exportar; no hay pantalla de seguro.

**Propuesta: sección «Seguro»** con: total asegurado vs. mercado, relojes sin asegurar, infraasegurados (mercado > asegurado + 10 %), valoraciones con más de 2 años (plazo que cita alguna fuente; que sea configurable), huecos de expediente, y **asistente de informe**: qué relojes, qué datos, anexos, vista previa y lista de avisos antes de exportar. Más «Ficha de venta» (sin precios de compra) y «Denuncia por robo» (serie + fotos) por reloj.

Referencia: las aseguradoras suelen pedir marca, modelo, referencia, serie, fotos y justificante; el umbral para exigir tasación cambia según la compañía.

## 13. Menú de barra y widgets (código)

- **Menú:** solo una lista de todos los relojes con casilla. Con 100 es una columna interminable. **Propuesta:** ventana pequeña (`.window`) con buscador, 5 sugeridos, «Medir ahora», sesiones abiertas y próximas tareas.
- **Widgets** (colección, hoy, próximo servicio): correctos. Faltan variación de valor, sesión de medición pendiente y deseado cerca del objetivo.

## 14. Formularios (`sheet-*`)

- **Añadir/editar:** limpio, pero serie, valor asegurado y valor de mercado están en «Opcional»; no hay foto, gastos adicionales ni estado al comprar; etiquetas genéricas («Conjunto», «Opcional»). Con 25 relojes por dar de alta: «Guardar y añadir otro», duplicar, y completar en tabla.
- **Valoración:** no muestra el valor anterior ni la diferencia; no permite actualizar varios. **Propuesta:** «Revisión de valores» en tabla para toda la colección.
- **Servicio:** la lectura de factura en el Mac es excelente; el taller debería autocompletarse.
- **Recordatorio y uso:** bien. En uso, permitir varios días (un viaje).
- **Deseado:** añadir prioridad y enlace a notas.

## 15. Búsqueda, Ajustes, Ayuda, vacío

- **Búsqueda** (`search-dark`): icono de reloj genérico, sin foto, valor ni estado; el resto de la ventana vacío. Añadir miniatura, datos y búsqueda por vendedor o taller.
- **Ajustes:** claros. Falta datos del titular y póliza, tolerancias y **copia de seguridad automática** visible con «última copia hace N días»: con todo solo en este Mac, es lo que más me inquieta.
- **Ayuda:** suficiente.
- **Vacío:** bonito; los tres botones de cristal parecen deshabilitados, sobre todo «Trae tus datos».

---

## 16. Propuesta de estructura

Barra lateral: **Hoy · Colección · Precisión · Cuidado** / **Mercado** (Deseados, Vendidos) / **Patrimonio** (Estadísticas, Seguro, Documentos).

Reglas para todas las vistas:
1. Toda lista de relojes se busca, ordena y filtra; todo selector de reloj es el mismo popover con buscador y miniaturas.
2. Todo total de dinero dice cuántos relojes cubre.
3. Aprovechar el ancho (tablas y dos columnas), en vez de columnas de 900–1100 pt centradas.
4. Cifras a la derecha, con millares agrupados.
5. Un único cálculo de «pendientes» para barra lateral, Hoy y Cuidado.

## 17. Orden de ejecución sugerido

1. Ordenar/filtrar/totales en galería y lista; selector de reloj con buscador.
2. Venta (modelo + hoja + vista Vendidos) y corregir la ganancia de vendidos en tabla y CSV.
3. Seguro: valor asegurado visible, avisos y PDF completo.
4. Cabecera plegable en la ficha y Resumen como pasaporte.
5. Precisión como sección, con ronda de medición.
6. Estadísticas y Documentos densos.

## Referencias consultadas

- [WatcheePro](https://apps.apple.com/bb/app/watcheepro-for-ipad/id6475345210), [Watchee](https://apps.apple.com/us/app/watchee/id1438199765): según la búsqueda, registran ventas y beneficio de los vendidos; es el mínimo que se espera.
- [WristTrack](https://apps.apple.com/app/id1642718252): seguimiento de precisión.
- [Brite · documentación para seguro](https://help.brite.co/en/articles/5201494-insurance-documentation-faq), [Progressive](https://www.progressive.com/answers/watch-insurance/), [Bob's Watches](https://www.bobswatches.com/rolex-blog/watch-101/luxury-watches-and-insurance-do-you-need-it.html), [European Watch Co.](https://www.europeanwatch.com/blog/digital-security-watch-collectors-protect-insurance-documents).

Son resúmenes de búsqueda, no una revisión de esas apps ni de ninguna póliza concreta.
