# Ficha de reloj: cabecera, métricas y Resumen

**Nota: 4/10.** La identidad del reloj está bien resuelta. Debajo, todo pesa igual: 7 cifras planas, 8 pestañas y un Resumen que es un registro de fechas. No responde "¿está bien mi reloj?, ¿qué tengo que hacer?, ¿cuánto vale?".

Zona: `Features/WatchDetail/WatchDetailView.swift`, `WatchOverviewTab.swift`, `Features/Wear/WatchWearSection.swift`. La ficha solo se abre en ventana aparte (`WatchWindowView`, mínimo 620x460).

## Qué se ve primero / qué debería verse
- Ahora: foto, nombre, referencia, rejilla de 7 métricas (5+2 huérfanas), 8 pestañas y 8 fechas largas.
- Debería: nombre y foto; estado con su acción ("Excelente, +3,7 s/día"; "Revisión completa en 4 semanas" + botón); valor y ganancia; "Usar hoy" y "Medir".
- Con 460 pt de alto (mínimo), las pestañas empiezan hacia los 474 pt de la captura: quedan fuera de pantalla (estimación sobre la captura).

## Problemas por gravedad

### Alta
1. **Sin acciones principales en pantalla.** La barra solo tiene el lápiz (Editar). Medir, Registrar servicio, Valorar y Recordatorio existen como botones directos en la Touch Bar (`touchBarLayout`), no en la cabecera. Solución: barra con "Medir" (prominente), "Usar hoy" y un menú "Registrar" (servicio, valoración, recordatorio, uso de otro día).
2. **Ocultar valores no oculta.** "Actividad reciente" muestra "Estimated value 6900 €" y siguientes sin `.sensitive()` (`EventRow`, `WatchOverviewTab`, `WatchHistoryTab`). La cabecera sí difumina, así que la privacidad queda anulada unas líneas más abajo. Solución: marcar el título de los eventos de valoración como sensible.
3. **7 métricas sin jerarquía.** El recordatorio pendiente, lo único accionable, está en la segunda fila, mismo tamaño y gris. "Excelente" no tiene color ni motivo, aunque `WatchHealthService` ya calcula `reasons`. Solución: 2 bloques grandes (Estado y Valor) y una línea de aviso con botón.
4. **Inglés en la interfaz en español.** "Days Worn This Year" y "7 of 90 days" (`WatchWearSection`; `MetricView` recibe `String` y no traduce el literal); "Estimated value X" y "5 measurements" (`WatchTimeline.swift`). Solución: `loc(...)` con plurales; para valoración ya existe la clave "Estimated value %@". ("Full service" parece dato de ejemplo.)

### Media
5. **Duplicados.** "Último uso" sale dos veces en la misma pantalla. "Última medición" y "Estado de la medición" son un concepto. "Actividad reciente" es un recorte de la pestaña Historial. Valor y ganancia vuelven en la pestaña Valor.
6. **Uso domina el Resumen.** 4 métricas y 8 filas "miércoles, 14 de octubre de 2026" ocupan unos 500 pt de alto. "10 %" y "7 de 90 días" no llevan a ninguna decisión. Solución: una línea "24 días este año, último hace 2 semanas" + "Usar hoy"; las fechas, en Historial.
7. **8 pestañas** en un control segmentado. Solución: 4: Resumen, Cuidado (Medición + Servicio), Valor, Archivo (Documentos + Fotos + Detalles). Historial pasa a "Ver todo" en Resumen.
8. **"Actividad reciente" es ruido:** 4 de 6 filas son valoraciones casi iguales, cada una con "Datos de ejemplo". Solución: máximo 3 hechos, valoraciones fuera.

### Baja
9. Menú "Foto" permanente bajo la imagen: es la acción menos frecuente y hay pestaña Fotos. Pasar a menú contextual / arrastrar.
10. El crédito "Foto de catálogo · Dials" tapa el brazalete con enlace azul (quizá el material sale mal en la captura). Moverlo fuera de la imagen o a Detalles.
11. "Último servicio: el año pasado" es vago; mostrar mes y año.
12. La referencia (`title3` monoespaciada) compite con las cifras; bajar a `callout`.

## Quitar / fusionar / esconder
- **Eliminar:** "Proporción de uso este año", "Últimos 90 días" (van a Análisis), "Último uso" duplicado, Actividad reciente tal como está.
- **Fusionar:** medición + estado; 8 pestañas en 4.
- **Esconder:** lista de fechas de uso, menú Foto, campo de nota (tras "Añadir nota"), crédito de catálogo.

## Pantalla propuesta
```
[foto 140]  OMEGA                       [Usar hoy] [Medir] [...]
            Speedmaster Professional
            310.30.42.50.01.001 · 2020 · Cal. 3861

 ! Revisión completa en 4 semanas                  [Registrar servicio]

 ESTADO                          VALOR
 Excelente  (verde + icono)      6.900 €
 +3,7 s/día · 16 dic             +600 € (+9,5 %)
 Último servicio: mar 2025

 [ Resumen | Cuidado | Valor | Archivo ]
 Uso: 24 días este año · último hace 2 semanas
 Notas  + Añadir
 Últimos hechos (3)                                   Ver todo
```
Sin avisos, la banda no se muestra. En relojes soñados: precio, objetivo y distancia como bloque único; prioridad junto al nombre.
