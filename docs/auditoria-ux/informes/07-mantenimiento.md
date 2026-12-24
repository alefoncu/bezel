# Mantenimiento y servicio

**Nota: 4,5/10.** La pantalla es un volcado de base de datos, no una lista de tareas. Dice qué datos tiene cada reloj, no qué hay que hacer. Desde ella no se puede marcar nada como hecho.

## Qué se ve primero y qué debería verse
- **Hoy:** 7 columnas y 7 filas con el mismo peso. 4 filas dicen "Desconocido / Ninguno registrado / — / Nada previsto / Nunca registrado", unas 20 celdas de "no sé nada". Lo único urgente (Hublot, Atención) no dice por qué.
- **Debería:** "Hublot: revisa la marcha" con un botón. Después "Speedmaster: revisión completa en 1 mes" y "Datejust: prueba de agua en 2 meses". El resto, plegado en "4 relojes sin historial".

## Problemas por gravedad

### Alta
1. **Columnas en lugar de motivo** (`MaintenanceView.swift`). `summary.reasons` ya existe, pero solo sale en el inspector. "Atención" y "Estado de medición: Atención" repiten el dato sin explicarlo. Solución: fila con reloj, motivo, fecha y acción.
2. **No se puede completar un recordatorio desde Mantenimiento.** El menú contextual y `MaintenanceInspectorView` solo añaden. "Marcar como hecho" solo existe en la ficha, pestaña Servicio. Solución: botón "Hecho" en la fila y en el inspector.
3. **El diálogo de servicio puede cerrar recordatorios sin que se vea** (`ServiceRecordSheet`). Los interruptores "Marcar ... como hecho" vienen activados y están al final del formulario, bajo Documentos, fuera de los 660 pt. Solución: subirlos justo bajo Tipo/Fecha, o poner un resumen junto a "Añadir" ("Cerrará: Revisión completa").
4. **Diálogo de servicio demasiado largo.** Factura, 5 campos, 5 interruptores, 3 textos, garantía, documentos y recordatorios. En la primera vista no caben ni los interruptores. Solución: Tipo, Fecha, Coste, Taller y "Adjuntar o leer factura". El resto en un desplegable "Más detalles". Los interruptores, preseleccionados según Tipo.
5. **Con inspector a 1280 la tabla se rompe** (`inspector-maintenance`): "Descono...", "Ninguno regist...", "Estado de medi..." y Prueba de agua fuera de pantalla. El panel en blanco parece artefacto de captura; el truncado no.

### Media
6. **La ficha entierra la pestaña** (`WatchDetailView.ownedMetrics`): 7 métricas antes de las pestañas. "Último servicio" y "Próximo recordatorio" repiten lo que hay debajo, y con otro formato ("el año pasado" frente a "hace 14 meses" en la tabla). Solución: cabecera con 2 o 3 datos, uno de ellos el estado de mantenimiento.
7. **La pestaña Servicio no jerarquiza** (`WatchServiceTab`). El recordatorio que vence en un mes es texto gris pequeño; los dos botones "Añadir..." pesan más. "Marcar como hecho" parece desactivado. Editar y borrar solo por clic derecho o doble clic.
8. **Inglés en la interfaz:** "Due 22 ene 2027" (visible). En código también "Overdue since", "repeats every N months", "Parts:" y en `MaintenanceOverview` "is overdue." / "is due". Además, "1 requieren atención" no concuerda.
9. **Recordatorio con campos de más** (`ReminderSheet`). "Título" repite el tipo; "Notas" ocupa una sección vacía; la nota sugiere "cada 12 meses" con "Repetir" apagado; cambiar de tipo apaga Repetir. Solución: Tipo, "Cuándo" (6 meses, 1 año, 5 años, otra) y Repetir activado si hay sugerencia. Título solo para Personalizado.

### Baja
10. Tipo por defecto "Inspección" y selector de moneda como fila propia: poner la moneda junto al coste.
11. El texto de Apple Intelligence son dos líneas en lo alto del diálogo: pasarlo a una ayuda.

## Quitar, fusionar, esconder
- **Eliminar** columnas "Tiempo desde el servicio" (duplica "Último servicio") y "Estado de medición" (ya cuenta en Estado; pertenece a Medición).
- **Esconder** "Prueba de agua" y "Último servicio" en el inspector o la ficha.
- **Fusionar** la sección Mantenimiento con el bloque de atención del Resumen (`AttentionService` ya calcula vencidos y próximos a 90 días) en una sola lista "Por hacer". Si se mantiene la entrada lateral, que abra esa lista.
- **Fusionar** Documentos del servicio y "Leer una factura" en una sola zona de soltar archivo.
- **Fusionar** 5 interruptores en fichas compactas, dentro de "Más detalles". "Caja pulida" y "Brazalete pulido" pueden ser uno.
- **Eliminar** el botón "Abrir en ventana nueva" del inspector (ya está en doble clic y menú).

## Pantalla propuesta

```
Mantenimiento                                   [+ Registrar servicio]

REQUIERE ATENCIÓN
! Hublot Classic Fusion   La marcha ha empeorado          [Ver medición]

PRÓXIMOS 90 DÍAS
  Omega Speedmaster       Revisión completa · en 1 mes    [Hecho]
  Rolex Datejust 41       Prueba de agua · en 2 meses     [Hecho]

> 4 relojes sin historial                        [Añadir recordatorio]
```
"Hecho" abre el diálogo corto de servicio ya relleno. El historial completo vive en la ficha. Los relojes al día no se listan; si no hay nada: "Todo al día".

Pestaña Servicio: primero una tarjeta "Próximo: Revisión completa, 22 ene 2027 [Hecho]", debajo el historial en una línea por registro, y un solo menú "Añadir".
