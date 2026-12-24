# 11. Informes, exportación, importación y copias

## Veredicto
Es un volcado de formatos, no una pantalla de tareas: diez filas idénticas, diez botones grises y un párrafo en cada una. Además, "Informes" no enseña ningún informe y la copia de seguridad, lo único crítico, va la octava. **Nota: 3,5/10.**

## Qué se ve primero y qué debería verse
- **Hoy** (sec-reports, 1280x800): título, párrafo legal y seis "Exportar CSV…" seguidos. "Restaurar una copia" queda fuera de pantalla. No hay botón principal ni fecha de la última copia.
- **Debería**: (1) ¿están a salvo mis datos?: última copia y "Guardar copia"; (2) "PDF para el seguro"; (3) restaurar o importar; (4) las hojas de cálculo, plegadas.

## Problemas por gravedad

### Alta
1. **La "Copia de seguridad completa" no es completa.** No incluye fotos ni archivos de documentos (`ReportsView.swift`), y solo se dice al final de un texto de cuatro líneas. Quien pierda el Mac pierde facturas y garantías. Solución: un paquete único con los archivos dentro. Mientras tanto, llamarla "Copia de datos (sin fotos ni documentos)".
2. **Copias repartidas en dos sitios que no se entienden entre sí.** La cifrada solo se crea en Ajustes > Datos y copia; la normal está en Informes y también en Ajustes. Si en Informes se restaura una cifrada, sale un error que manda a Ajustes (`handleImport`). Solución: un único "Guardar copia" con la casilla "Proteger con contraseña" y un único "Restaurar" que detecte el cifrado y pida la contraseña ahí mismo.
3. **"Exportar colección…" (menú, acciones rápidas, Touch Bar) guarda un JSON de copia** (`AppRouter.swift:152`), no una lista ni un PDF. Solución: renombrar a "Guardar copia de seguridad…" y añadir "PDF para el seguro…".
4. **Dos entregables "para el seguro", ninguno completo.** "Inventario para seguro" es un CSV sin fotos. El PDF, que se anuncia como útil para aseguradoras, no lleva el valor asegurado (`CollectionPDF.row`) y sí ganancia o pérdida en verde y rojo. Solución: un solo "PDF para el seguro" con foto, referencia, número de serie, valor asegurado (o estimado), estado del conjunto y total; sin precio de compra ni ganancia.

### Media
5. **Textos en inglés dentro de una app en español**, porque se construyen como `String` sin `loc`: "Saved “…”.", "Imported N watches.", "already present", el aviso de fotos ausentes (`ReportsView`), "ready to import, … skipped", "Import N Watches", "Row N" (`ImportPlanSheet`), errores de `CSVImporter` y `RestoreError`, y "watch/watches" dentro del diálogo "Restore Backup?". Solución: `String(format: loc(...))` y plurales en el catálogo.
6. **Sin copia automática ni recordatorio.** Nada en esta pantalla dice cuándo se hizo la última. Solución: tarjeta de estado arriba ("Última copia: hace 34 días", en ámbar si pasa de 30) y copia automática semanal a una carpeta elegida.
7. **Los CSV salen con cabeceras en inglés, separados por comas y sin BOM** (`ReportBuilder`, `CSV.swift`). Riesgo, no probado aquí: en Excel en español, todo en una columna y acentos rotos. Solución: cabeceras localizadas, `;` según la región y BOM.
8. **El éxito aparece entre las dos listas**, en gris, lejos del botón pulsado. Solución: confirmación junto al botón, con "Mostrar en Finder".

### Baja
9. Título repetido (barra de ventana y contenido) y el mismo icono de tabla seis veces: no ayuda a distinguir nada.
10. Con la colección vacía, `NoWatchesView` manda "Importar un CSV o una copia" a una sección llamada Informes. Solución: abrir directamente el selector de archivo.

## Qué quitar, fusionar o esconder
- **Eliminar:** CSV de mediciones e inventario de documentos (no sirven fuera de la app); CSV de mantenimiento (la sección Mantenimiento ya lo muestra).
- **Fusionar:** Resumen + Historial de propiedad + Inventario para seguro en un solo "Hoja de cálculo (todo)"; Inventario para seguro + PDF en "PDF para el seguro"; copia normal + cifrada + restaurar + verificar en un bloque "Copia de seguridad".
- **Esconder:** "Informes" sale de la barra lateral. Exportar e importar van al menú Archivo (lo estándar en macOS) y las copias a Ajustes > Datos y copia. Si se quiere mantener la entrada, llamarla "Exportar y copias".

## Propuesta de pantalla (sin scroll)
```
Exportar y copias

[ Tus datos ]  Última copia: hace 34 días
               [Guardar copia…]  (principal)    Restaurar…
               [ ] Proteger con contraseña

PDF para el seguro      3 relojes · 24.500 EUR     [Crear PDF…]

Hoja de cálculo         [Exportar…]     Importar…

> Otros formatos
```
Máximo una línea de texto por bloque. De diez botones iguales se pasa a una acción principal y tres secundarias. El párrafo de privacidad se reduce a "Todo se queda en este Mac".

*Capturas: la barra lateral en blanco es artefacto. Los textos en inglés se deducen del código; no se han visto en ejecución.*
