# 05 · Ficha del reloj: Valor, Historial, Fotos, Detalles y registrar valoración

## Veredicto (nota: 4/10)
Ocho pestañas para un solo reloj son el doble de las necesarias. Historial y Detalles repiten lo que ya hay, Fotos está casi siempre vacía y Valor dice la misma cifra tres veces antes de llegar a una lista de 37 filas. Bastan **4: Resumen, Valor, Cuidado, Archivo**.

## Qué se ve primero y qué debería verse
- **Hoy:** foto, nombre, 7 métricas en dos filas y un selector de 8 segmentos. El contenido de la pestaña empieza hacia el 60 % de la ventana de la captura; con el mínimo de 460 pt de alto (`WatchWindowView`) no se ve nada de él.
- **Debería:** nombre, valor con ganancia, lo que hay que hacer ahora ("Revisión en 4 semanas") y una acción (Usar hoy / Medir).

## Problemas por gravedad

### Alta
1. **Borrado de foto sin confirmación.** Cabecera, menú "Foto > Eliminar foto" (`WatchDetailView.removePrimaryPhoto`) borra directamente. La pestaña Fotos sí pide confirmación y avisa de que el archivo se elimina del Mac y no se puede deshacer. Solución: la misma confirmación, o quitar ese elemento del menú.
2. **Historial enterrado en valoraciones** (`WatchHistoryTab`). Las estimaciones mensuales automáticas tapan la única inspección y las sesiones de medición. Además duplica la "Actividad reciente" de Resumen y el "Historial de valoraciones" de Valor. Solución: eliminar la pestaña; en Resumen, 3 eventos (sin valoraciones) y "Ver todo" en una hoja con el filtro.
3. **Valor repite** (`WatchValueTab`). 6900 € sale en cabecera, sección Mercado y primera fila del historial; la ganancia, dos veces; la compra, en línea del gráfico, sección y Detalles. Tres secciones con tres notas al pie explicativas. Solución: gráfico + 3 cifras (Pagado · Mercado · Asegurado) + una línea de origen y fecha; historial plegado.
4. **Fotos contradice la cabecera.** Con la foto de catálogo visible arriba dice "Todavía no hay fotos". Solución: fundir en una galería bajo la foto de cabecera (clic = galería, soltar = añadir) o dentro de Archivo, con texto "Aún no tienes fotos propias".

### Media
5. **Detalles es un volcado** (`WatchDetailsTab`): unas 27 filas; repite marca, modelo, referencia, año, calibre, precio y fecha de compra. "Estado al comprar" y "Estado" compiten; 7 filas de "Set". Los huecos salen como "—". Solución: desplegable "Ficha completa" en Resumen; ocultar vacíos; Set en una línea ("Caja y papeles: sí · faltan eslabones"); nº de serie arriba con copiar.
6. **Inglés en una app en español:** "Purchase Date", "As of", "Show All 37", "Estimated value 6900 €" (`WatchTimeline.swift:72`), "5 measurements", "Days Worn This Year", "7 of 90 days", rangos "ALL/1Y". Son cadenas sin `loc()` en el código, no artefacto de captura.
7. **Barra del gráfico saturada:** título, 5 rangos y 2 botones en una fila. Solución: rangos 1A · 5A · Todo; "Actualizar precio" y "Registrar" en un menú o un único botón.
8. **"Datos de ejemplo (no es un valor real)" en cada fila** (son datos de muestra, pero con datos reales el origen también se repetiría). Solución: mostrarlo una vez y marcar solo las filas de origen distinto.
9. **Borrar una valoración solo por clic derecho.** Aceptable en Mac, pero invisible; añadir "…" al pasar el ratón.

### Baja
10. **Hoja Registrar valoración** (`RecordValuationSheet`; el título desplazado puede ser artefacto): el campo de importe no parece un campo y no muestra el valor actual. Solución: importe grande, enfocado, con "Actual: 6900 €"; fecha y nota bajo "Más opciones"; fuera el pie.
11. La curva suavizada del gráfico sugiere valores intermedios que no existen; usar líneas rectas.

## Quitar / fusionar / esconder
| Función | Acción |
|---|---|
| Pestaña Historial | Eliminar (hoja "Ver todo") |
| Pestaña Detalles | Fusionar en Resumen, plegada |
| Pestaña Fotos | Fusionar en Archivo con Documentos |
| Medición + Servicio | Fusionar en "Cuidado" |
| Historial de valoraciones | Esconder plegado |
| Rangos 1M y 6M | Eliminar (datos mensuales) |
| Menú "Foto" bajo la imagen | Esconder en menú contextual / galería |

Reloj soñado: solo Resumen y Valor (hoy 5 pestañas); incluso sin pestañas.

## Propuesta de pantalla
```
[foto/galería]  OMEGA Speedmaster Professional        [Usar hoy] [Editar]
                6900 €  +600 € (+9,5 %)
                Revisión en 4 semanas · Precisión excelente (+3,7 s/día)

        [ Resumen | Valor | Cuidado | Archivo ]

Resumen : Último uso y días este año · 3 eventos (Ver todo) · Notas · > Ficha completa
Valor   : gráfico [1A 5A Todo] [Registrar valoración]
          Pagado 6300 € · Mercado 6900 € · Asegurado 7500 €
          Origen y fecha en una línea · > Valoraciones (37)
Cuidado : próxima tarea · precisión [Medir] · servicios
Archivo : documentos · fotos
```
En Resumen, la lista de 8 fechas de uso sobra: basta "Último uso: hace 2 semanas · 24 días este año".

Orden de trabajo: 1 (confirmación), 6 (textos), pestañas 8→4, cabecera 7→3 datos, Valor.
