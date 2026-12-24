# Bezel visto por dos usuarios

24 de diciembre de 2026. Fuentes: las 36 capturas de `docs/diseno-v2/antes/` y lectura del código. No se ha usado la app en vivo: lo marcado *(código)* no está comprobado en pantalla.

- **C** = coleccionista que la usa a diario y quiere sentir orgullo de sus relojes.
- **N** = usuario nuevo que la abre por primera vez.

Notas de 1 a 10.

## Veredicto

La app ya se entiende. No emociona y en varios sitios no cumple lo que promete. Parece un gestor de tareas y una hoja de cálculo sobre relojes, no una vitrina: la foto, que es lo que se ama, es casi siempre una miniatura, y tres de los siete relojes del ejemplo son un icono gris.

| Pantalla | C | N |
|---|---|---|
| Primer arranque | 4 | 5 |
| Hoy | 4 | 6 |
| Relojes, galería | 6 | 7 |
| Relojes, lista | 4 | 5 |
| Ventana mínima | 4 | 4 |
| Búsqueda | 4 | 6 |
| Ficha: cabecera y Resumen | 5 | 6 |
| Ficha: Valor | 7 | 6 |
| Ficha: Cuidado | 6 | 4 |
| Ficha: Archivos | 3 | 4 |
| Ficha de deseado | 4 | 5 |
| Cuidado | 6 | 6 |
| Medición | 7 | 4 |
| Estadísticas | 4 | 4 |
| Documentos | 3 | 4 |
| Deseados | 8 | 7 |
| Vendidos *(código)* | 2 | 2 |
| Alta de reloj | 4 | 4 |
| Editar reloj | 5 | 5 |
| Hoja de medición | 6 | 5 |
| Hoja de servicio | 4 | 5 |
| Recordatorio, valoración, uso | 6 | 7 |
| Alta de deseado | 6 | 5 |
| Comparar | 7 | 6 |

## Fallos de funcionamiento (antes que el diseño)

1. **Registrar un servicio desde el aviso no apaga el aviso** *(código)*. El botón «Registrar servicio» abre el formulario con Tipo = «Inspección» (`ServiceRecordDraft.serviceType`). Solo «Revisión completa» y «Prueba de agua» completan recordatorios (`completesReminderKinds`), así que el interruptor «marcar como hecho» no aparece y «Full service» sigue pendiente después de guardar. Arreglo: abrir la hoja con el tipo del recordatorio y el interruptor ya activado.
2. **La misma tarea tiene dos acciones distintas.** En Hoy es «Registrar servicio»; en Cuidado, «Marcar como hecha», que cierra el recordatorio sin crear ningún registro *(código)*. El historial del reloj se queda vacío. Debe haber un solo camino: «Hecho…» abre el servicio relleno.
3. **Hoy esconde lo urgente.** Cuidado pone el Hublot (marcha alterada) en «Ahora», pero Hoy lo deja fuera tras «Mostrar los 4» y enseña antes una prueba de agua del mes que viene. `AttentionService.items` ordena el cambio de marcha detrás de todos los vencimientos.
4. **La segunda lectura se olvida** *(código)*. Medir exige volver horas después y no se programa ningún aviso. La app dice «toma otra medición más tarde» y ahí termina.
5. **No se puede vender un reloj** *(código)*. Hay pestaña «Vendido», pero ninguna acción asigna `.sold` ni pide precio o fecha de venta; solo existe «archivar».
6. **Estadísticas: el gráfico de uso está roto.** Las barras tachan los nombres de los relojes (`insights-dark.png`).
7. **Rangos en inglés** en el historial de marcha: «7D 30D 3M 1Y ALL», mientras Valor dice «1 M … Todo».
8. **Ventana mínima: desaparece «En colección / Deseados / Vendido»** dentro de «»», junto con la vista de lista.
9. Ajustes aún habla del «fondo animado», que ya se ha borrado *(código)*.

(«Full service», «Water resistance test» e «Insurance Valuation» parecen datos de ejemplo. Aun así, la primera impresión es de app a medio traducir: conviene traducir también el ejemplo.)

## Pantalla a pantalla

### Primer arranque (`empty-dark`)
- **Me gusta:** título claro y tres entradas.
- **No me gusta:** un reloj de pared genérico como imagen de una app de relojes de lujo. «Introdúcelo a mano» es falso: el alta tiene catálogo, que es lo mejor de la app. «Prueba un ejemplo» crea *un* «Field Watch» sin foto, sin historial y dentro de tus datos reales *(código)*: enseña la app en su peor versión.
- **Qué haría:** un único protagonista, un buscador grande «¿Qué reloj llevas puesto?» con resultados con foto. El ejemplo, una colección de demostración completa, separada y con «Salir de la demo».

### Hoy (`today-*`)
- **Me gusta:** «Hoy en la muñeca» con foto; el valor se lee de un vistazo; cada tarea tiene su botón.
- **No me gusta:** lo primero que veo de mi colección es «4 cosas por hacer», como en el trabajo. Mis siete relojes no aparecen. La mitad inferior está vacía. Dos de las tres tareas muestran el icono gris. El usuario nuevo no sabe qué es «Medición a medias».
- **Qué haría:** cabecera con el reloj de hoy en grande (media pantalla, fondo cuidado, «llevas 36 días con él este año», botón «Cambiar» con miniaturas y no un menú de texto). Debajo, las tareas en formato compacto. Debajo, la vitrina: tira de todas las piezas. El valor, con una línea de tendencia. Si no hay tareas, que la pantalla sea un premio y no «Todo al día».

### Relojes, galería (`watches-*`)
- **Me gusta:** las fotos de catálogo sin fondo son preciosas; marca, modelo y referencia bien jerarquizados.
- **No me gusta:** tres Rolex, los relojes de los que más presumiría, salen como un recuadro gris idéntico. Bajo cada reloj, «-27,9 % +8,3 s/día» sin etiqueta: un juicio en la vitrina que el nuevo no entiende. Hueco fijo entre modelo y referencia. Orden alfabético sin opción de cambiarlo.
- **Qué haría:** tarjetas grandes como las de Deseados; solo foto, marca, modelo y, si acaso, valor; porcentaje y marcha al pasar el cursor. Sin foto: esfera dibujada con la inicial de la marca y un botón «Añadir foto» (se puede arrastrar encima). Marca de «hoy en la muñeca» y ordenar por uso, valor, marca o compra.

### Lista (`list-dark`)
- **Me gusta:** densa y ordenable.
- **No me gusta:** «Último uso» queda cortado fuera de pantalla («hace…», «el añ…»); referencia truncada; media ventana de rayas vacías; ninguna miniatura.
- **Qué haría:** miniatura en la primera columna, fundir compra, valor y ganancia en dos columnas y una fila de totales al pie.

### Ventana mínima (`min-*`)
- **Me gusta:** la ficha y Cuidado aguantan bien.
- **No me gusta:** el filtro principal desaparece; en la galería solo cabe una fila; el título de la ficha se corta; en Cuidado se trunca «Tarjeta de garan…».
- **Qué haría:** el filtro de alcance como fila propia del contenido, barra lateral más estrecha y título de ficha solo con el modelo.

### Búsqueda (`search-dark`)
- **Me gusta:** rápida y limpia.
- **No me gusta:** tres iconos de reloj iguales en vez de las fotos; el título sigue diciendo «Hoy».
- **Qué haría:** miniaturas, valor a la derecha y título «Resultados».

### Ficha: cabecera y Resumen (`detail-overview-*`)
- **Me gusta:** «Usar hoy» y «Medir» a la vista; las tres cifras; «Excelente» en verde.
- **No me gusta:** el momento de orgullo es una foto de 150 pt, recortada y con «Foto de catálogo · Dials» encima del reloj. A la derecha, 60 % vacío. El aviso naranja pesa más que el reloj. El «Resumen» es una lista de fechas largas. El «+» de arriba añade *otro* reloj, no algo a este. No hay historia: cuándo lo compré, dónde, cuánto hace que es mío.
- **Qué haría:** héroe a todo el ancho (foto de 360 pt o más, clic para verla a pantalla completa, galería de fotos propias), línea «Tuyo desde hace 3 años · comprado en…», crédito fuera de la foto, aviso como chip bajo el nombre. En lugar de la lista, un calendario de uso tipo mapa de calor. Resumen con especificaciones y notas.

### Ficha: Valor (`detail-value-*`)
- **Me gusta:** la mejor pantalla: gráfico claro, línea de compra, rangos.
- **No me gusta:** toda la ficha repite arriba «6900 €»; el suavizado dibuja picos que no existen; no se explica de dónde sale el precio ni su fecha.
- **Qué haría:** «Mediana de anuncios en Dials · hoy», línea recta entre puntos y botón de expandir que no tape el eje.

### Ficha: Cuidado (`detail-care-*`)
- **Me gusta:** la cifra de marcha enorme y la explicación en frases.
- **No me gusta:** «Excelente» sale tres veces y «+3,7» cuatro; el gráfico queda cortado y el servicio aún más abajo; «± 0,1 s/día · confianza» no dice nada al nuevo; el 0,1 contradice el «cuarto de segundo» que advierte la hoja.
- **Qué haría:** un dial o banda de tolerancia con la aguja en +3,7, una sola frase de veredicto y el historial de servicio como línea de tiempo al mismo nivel que la marcha.

### Ficha: Archivos (`detail-files-dark`)
- **Me gusta:** Espacio para vista rápida y arrastrar para añadir.
- **No me gusta:** una tabla tipo Finder con filas vacías para un solo PDF; miniaturas en blanco; las fotos, que es lo que quiero ver, quedan fuera de pantalla.
- **Qué haría:** fotos primero en mosaico grande; documentos como tarjetas; huecos visibles «Factura», «Garantía» que invitan a soltar el archivo.

### Ficha de deseado (`detail-dream-dark`)
- **Me gusta:** «Mover a mi colección» y el precio objetivo.
- **No me gusta:** la cifra clave sale truncada («600 € por encima del objetivo…»); debajo, seis filas iguales de «Datos de ejemplo».
- **Qué haría:** foto grande y barra de distancia al objetivo; gráfico con la línea del objetivo en lugar de la lista.

### Cuidado (`care-*`)
- **Me gusta:** «Ahora» y «Próximos 90 días»; motivo y botón; papeles que faltan.
- **No me gusta:** puntos naranjas para todo; el bloque de papeles, con fondo de alarma, pesa más que las tareas; no hay ninguna sensación de «lo llevas bien». El nuevo no entiende «Water resistance test» con solo «Marcar como hecha».
- **Qué haría:** fecha grande a la izquierda, color solo para lo vencido, papeles en gris con «2 de 7 completos» y deslizar o clic derecho para posponer.

### Medición, vista de detalle (`timing-dark`)
- **Me gusta:** la frase «pasó de +3,8 a +7,9» es oro puro.
- **No me gusta:** está al final de un bloque de cinco viñetas; «Atención» sin botón para pedir cita o poner recordatorio.
- **Qué haría:** esa frase como titular, gráfico con banda de tolerancia y «Recordarme revisarlo».

### Estadísticas (`insights-dark`)
- **Me gusta:** las preguntas como subtítulos («¿Qué me pongo de verdad?»).
- **No me gusta:** gráfico roto; texto suelto sin agrupar; «Vacheron Constantin Overseas» centrado y partido; no hay botón para volver y nada queda marcado en la barra lateral; el nuevo solo llega tras dos clics escondidos.
- **Qué haría:** «Tu año en relojes»: ranking con fotos, el olvidado («llevas 3 meses sin ponértelo»), coste por uso con miniaturas. Exportable como imagen.

### Documentos (`documents-dark`)
- **Me gusta:** avisa de lo que falta.
- **No me gusta:** el aviso ocupa la cabecera; tabla administrativa; miniaturas blancas. Con la nueva navegación, el usuario nuevo apenas sabrá que esta pantalla existe.
- **Qué haría:** «carpeta de cada reloj» con su grado de completitud.

### Deseados (`dream-*`)
- **Me gusta:** es la única pantalla que emociona: fotos grandes, sparkline, distancia al objetivo.
- **No me gusta:** el botón de añadir es un destello, no un «+»; la línea es azul aunque el dato importante es «baja, buena noticia».
- **Qué haría:** usar este lenguaje en la colección propia y celebrar cuando se alcanza el objetivo.

### Vendidos *(código)*
- **Me gusta:** que exista.
- **No me gusta:** se llama «Vendido» y el vacío dice «Nada archivado»; no hay resultado de la venta.
- **Qué haría:** «Vender…» con fecha y precio, y una galería «Pasaron por tu muñeca» con ganancia y días de uso.

## Flujos

### Añadir un reloj (`sheet-add`, `sheet-edit`)
- **Me gusta:** solo marca y modelo son obligatorios; el catálogo rellena tres campos.
- **No me gusta:** el buscador parece un campo más, alineado a la derecha; resultados con foto de 36 pt; al elegir no se ve el reloj, solo se rellena texto. No hay foto en el alta. Precio y fecha están plegados en «Propiedad» y el valor en «Opcional». Editar es el mismo formulario largo.
- **Qué haría:** tres pasos ligeros: (1) buscador grande con rejilla de fotos, «No está: escribirlo»; (2) «¿Es este?» con la foto grande, «usar mi foto», precio y fecha; (3) la ficha recién creada con una entrada animada y «¿Lo llevas hoy?».

### Medir (`sheet-timing-*`)
- **Me gusta:** una instrucción, un botón, Intro funciona, confirmación con repetición.
- **No me gusta:** centésimas corriendo que distraen; «SYNC» es jerga en inglés; nada ayuda a anticipar el instante; el nuevo no sabe que no verá resultado hasta la segunda lectura.
- **Qué haría:** esfera grande con segundero y cuenta atrás hacia las 12, botón «¡Ahora!», indicador «Paso 1 de 2», y al guardar «Avisarme mañana a las 9:00» activado. El resultado, con celebración: «+3,7 s/día, mejor que la última».

### Registrar un servicio (`sheet-service`)
- **Me gusta:** cuatro campos, «Más detalles», leer una factura en el propio Mac.
- **No me gusta:** además del fallo 1, «Leer una factura» ocupa el primer tercio; «Coste» no parece un campo donde escribir; tipo «Inspección» por defecto.
- **Qué haría:** tipo heredado del aviso, zona de soltar la factura discreta y, al guardar, «Próxima revisión: ¿dentro de 5 años?».

### Otras hojas (recordatorio, valoración, uso, deseado, comparar)
- **Me gusta:** cortas, coherentes, con ayuda honesta. Comparar, con fotos, está muy bien.
- **No me gusta:** «Valor de mercado» no muestra el último valor; «Hora de inicio/fin» sobra en uso; en el alta de deseado, el texto de avisos es largo y confuso; comparar no resalta diferencias.
- **Qué haría:** mostrar el valor anterior como sugerencia, quitar las horas de la vista y marcar el mejor de cada fila.

### Barra de menús y Ajustes *(código)*
El menú permite marcar el reloj de hoy sin abrir la app: bien, pero es solo texto; añadiría miniaturas y «Medir». Ajustes tiene siete pestañas para muy pocos controles; las dejaría en tres.

## Lo que falta para que emocione y funcione

Por orden de impacto:

1. Corregir los fallos 1 a 5: que medir y registrar servicio cierren el círculo.
2. Ningún reloj sin imagen digna.
3. La foto como protagonista en Hoy, galería y ficha.
4. Alta guiada con «¿es este?».
5. Historia y recompensa: antigüedad, hitos, calendario de uso, «tu año en relojes».
6. Identidad propia: hoy es azul de sistema y cajas grises; no hay tipografía, acento ni fondo que digan «relojería».
7. Arreglar Estadísticas, idioma y ventana mínima.
