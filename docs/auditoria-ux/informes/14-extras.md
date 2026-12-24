# 14 · Funciones secundarias

**Nota: 4,5/10.** Hay buenas ideas (registrar uso en un clic, comando K), pero demasiadas puertas para lo mismo, extras que estorban a lo principal y medio sistema en inglés.

## Qué se ve primero vs qué debería
- Resumen: valor, gráfica, cifras repetidas, tarjeta de IA vacía y solo al final "Atención". Debería ser: valor, qué llevas hoy, Atención, gráfica.
- Barra: cuatro iconos sin texto (+, check, varita, inspector). Debería ser: "Usar hoy" con texto, +, buscar.
- ⌘K: 14 comandos fijos; los relojes quedan bajo el pliegue. Debería: relojes y "Usar hoy" primero.
- Comparar: referencia, año, calibre; "Días de uso" y "Última medición" cortados. Debería: valor, ganancia, uso, y la ficha técnica después.

## Problemas por gravedad

### Alta
1. **"Sorpréndeme" de la barra de menús registra un uso sin decir nada** (`MenuBarContent.surprise()`): elige al azar y llama a `WearService.wear`. Falsea el historial. Solución: eliminarlo de ahí, o que abra la hoja con confirmación.
2. **⌘K en inglés**: "Open Resumen", "Open Medición", "Open Grand Seiko…" (`QuickActionsSheet`, `"Open \(…)"` sin localizar), sheet-quickactions. Además dice "Colección deseada" y la barra lateral "Colección soñada". Solución: localizar, "Ir a %@", nombre único.
3. **Widgets sin traducción**: el target `BezelWidgets` solo incluye `[BezelWidgets, Shared]`, sin `Localizable.xcstrings` (project.yml). "on your wrist", "suggested", "Next Service", nombres de galería: todo en inglés. Atajos: "Suggest a Watch for Today" y diálogos sin clave en el catálogo. Ficha: "Days Worn This Year", "7 of 90 days" (watch-overview).
4. **El uso ocupa la primera pestaña de la ficha** (`WatchWearSection`): 4 métricas, "Último uso" duplicado con la cabecera y 8 fechas largas. Solución: una línea en cabecera ("24 días este año · último hace 2 semanas") + botón "Usar hoy"; la lista va a Historial.

### Media
5. **Resumen con IA** (`CollectionSummaryCard`): tarjeta grande con aviso legal y ningún contenido hasta pulsar; repite las cifras de arriba y empuja "Atención" fuera. El texto se pierde al cambiar los datos. Solución: eliminar.
6. **"Registrar uso"** (`WearLogSheet`): hora de inicio y fin se guardan y exportan, pero ninguna vista ni estadística las usa. Quitarlas; queda Día + Nota (popover, "Ayer" en un clic).
7. **Comparar** (`CompareWatchesSheet`): 11 filas sin destacar diferencias ni mejores; el pie tapa las dos últimas; el selector es un menú que se cierra tras cada marca. Solución: 5 filas clave + "Ver ficha técnica"; entrada solo desde la multiselección de Mis relojes.
8. **⌘K no incluye Sorpréndeme ni Comparar**, y "Usar hoy" solo aparece con un reloj seleccionado. Solución: "Usar hoy: <reloj>" al escribir su nombre, y como primeras filas.
9. **Touch Bar** (`NativeTouchBar` 367 líneas + `MainTouchBarLayout`): hardware que Apple ya no vende; duplica navegación, añadir, inspector y ⌘K. Coste de mantenimiento sin valor. Eliminar.

### Baja
10. Sorpresa (sheet-surprise): sin foto, el marcador ocupa 2/3 de la hoja. Reducirlo y añadir el motivo ("hace 5 días que no lo llevas" ya sirve). "Cerrar / Otro / Llevarlo hoy" es correcto.
11. Menú barra: un toggle por reloj sin orden útil. Ordenar por último uso, máximo 6.
12. Widgets: tres para una app de nicho; "Colección" y "Próximo servicio" aportan poco.

## Quitar / fusionar / esconder
| Función | Acción |
|---|---|
| Resumen con IA | Eliminar (dejar la lectura de facturas, que sí ahorra trabajo) |
| Touch Bar | Eliminar |
| Horas de inicio/fin | Eliminar |
| Sorpréndeme (barra de menús, menú Herramientas) | Fusionar: un único "¿Cuál me pongo?" dentro de "Usar hoy" |
| Menú varita | Eliminar de la barra |
| Comparar | Esconder: menú contextual con 2+ seleccionados |
| 3 widgets | Fusionar en uno "Hoy" (reloj puesto/sugerido + aviso urgente) |
| Intent "Valor de la colección" | Eliminar |
| Spotlight, intent "Registrar uso" | Mantener (invisibles, no abruman) |

## Propuesta ordenada
Barra: `[Usar hoy v]  [+]  [Buscar ⌘K]`
Menú "Usar hoy": recientes (6) / "¿Cuál me pongo?" / "Otro día…".
Resumen: 1) valor y variación, 2) "Hoy llevas X" o botón, 3) Atención (3 filas), 4) gráfica, 5) cifras.
⌘K vacío: Usar hoy (2 sugeridos), relojes recientes, Añadir reloj; el resto al escribir. Valorar unificarlo con la búsqueda de la barra.
