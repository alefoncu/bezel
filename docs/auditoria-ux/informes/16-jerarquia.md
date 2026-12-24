# 16 · Jerarquía visual y sistema de diseño

## Veredicto (nota: 4,5/10)
La base nativa es limpia, pero no hay jerarquía de sistema: casi todo sale como "etiqueta gris pequeña + cifra title3", con el mismo peso, así que el ojo no sabe dónde empezar. Lo urgente (avisos) queda bajo el pliegue y las mismas cifras se repiten en Resumen, Análisis y ficha.

## Se ve primero / debería verse primero
| Pantalla | Hoy | Debería |
|---|---|---|
| Resumen | 78.300 €, gráfica de 220 pt, 4 cifras, tarjeta IA | Qué hacer (avisos), valor y cambio |
| Ficha | foto + 7 métricas iguales + 8 pestañas | foto, nombre, valor y UN estado/acción |
| Mantenimiento | 7 columnas llenas de "Desconocido/Nunca registrado" | los 3 que piden algo |
| Medición | 4 razones + frase naranja | marcha + un veredicto de una línea |
| Informes | 9 botones iguales y párrafos | PDF y copia de seguridad |

## Problemas por gravedad
**Alta**
1. `OverviewView`: orden header, gráfica, rejilla, `CollectionSummaryCard`, `attentionSection`. "Atención" no se ve a 1280x800. Solución: avisos (máx. 3) justo bajo el valor; gráfica después, 160 pt.
2. Resumen: 78.300 € aparece dos veces ("Valor estimado"), y conviven +1530 € (año) con +3200 € (total) sin explicar. Borrar `summaryGrid`; dejar bajo el hero "+3200 € desde la compra" y el cambio del periodo junto al selector de la gráfica.
3. Ficha (`WatchDetailView`): 7 `MetricView` idénticas en 2 filas, luego 8 pestañas. "Último uso" repetido en la pestaña Resumen; "Última medición/Estado" repiten Medición. La pestaña "Resumen" solo contiene Uso. Solución: cabecera con valor grande (+% en la misma línea) y un único banner de estado ("Revisión en 4 semanas"); 4 pestañas: Estado (medición+servicio+uso), Valor, Archivo (documentos+fotos), Ficha técnica (detalles+historial).
4. `MaintenanceView`: cabecera dice "1 requieren atención" pero la tabla da igual peso a 4 filas vacías y 6 "Excelente". Agrupar "Ahora / Próximo / Sin datos (4)" plegado; columnas Reloj, Estado, Próxima revisión.
5. Medición: "Atención" junto a "confianza Alta", "dentro de ±15" y "precisión estable"; dos mensajes dicen lo mismo (razón de 90 días y frase naranja). Solución: titular "Revisar: la marcha se ha duplicado en 90 días", resto en "Por qué" plegado. Lista de sesiones: quitar Estado, Mediciones, Duración, Confianza si son constantes.

**Media**
6. Análisis (`InsightsView`): 5+3+3 métricas, barras, "coste por uso" (lista suelta, sin ordenar), cuidado y composición. La primera sección copia el Resumen. En las barras de uso los nombres se pisan con las barras (`HorizontalBarChart`; parece real). Dejar 3 bloques plegables; fusionar coste por uso con las barras. Nombres en azul a title3 compiten con los títulos; "Vacheron..." sale centrado y roto en 2 líneas.
7. Tipografía: 90+ estilos `.font` sueltos; 50 usos de `.caption` (etiquetas, notas, referencias) y héroes de 28/36/40/44/largeTitle según pantalla. Sin tokens.
8. Color: azul = enlace, selección, gráfica y barras; naranja = aviso; verde solo en el delta del Resumen. `HealthBadge` usa verde/azul/naranja, pero tablas y ficha muestran "Excelente" en blanco. En Mis relojes -27,9 % y +25,4 % se ven igual de grises.
9. Idioma mezclado que rompe la lectura rápida: "Full service ... is due dentro de 4 semanas", "Days Worn This Year", "7 of 90 days", "Purchase Date", "As of", "above target", "4 documents", "1Y/ALL". Parte pueden ser datos de ejemplo.
10. Barra de herramientas: 4-5 botones de icono sin texto (+, check, varita, inspector) antes del buscador.

**Baja**
11. Radios 5, 6, 8, 10, 12, 14, 16 y spacing 1, 2, 3, 6 fuera de `Spacing`.
12. Valor: la nota "Datos de ejemplo" repetida en cada fila; 3 pies explicativos. Origen una vez en la cabecera de la tabla; pies a tooltip.
13. Gráfica de marcha en blanco o comprimida en sec-timing*: probable artefacto de captura, verificar. Igual las tarjetas blancas de inspector-watch y los placeholders de Mis relojes.

## Reglas de sistema de diseño
1. **Una cosa grande por pantalla** (`hero` 40 semibold): valor, marcha o nombre. Nada más por encima de title2.
2. **4 niveles** en `Typography`: hero / sección (title3 semibold) / cuerpo (body, 13 pt) / meta (caption, gris). Cifras secundarias en body, no title3.
3. **Máximo 3 métricas** en fila; el resto en "Más" plegado.
4. **Orden fijo**: acción pendiente, respuesta principal, tendencia, detalle.
5. **Vacío = oculto**: sin "Desconocido", "Nunca registrado", "—" repetidos.
6. **Color con significado**: naranja actuar, rojo vencido, verde/rojo solo dinero, accent solo interactivo. Lo normal, sin color ni insignia.
7. **Listas**: 5 filas + "Ver todo".
8. **Texto**: una línea por explicación; metodología y avisos legales en popover "i".
9. Espacio: 8 dentro de grupo, 16 entre elementos, 32 entre secciones; radios 8 y 14.

## Quitar / fusionar / esconder
- Eliminar: `summaryGrid` del Resumen; `DailyGreeting`; sección "Colección" de Análisis; rejilla de relojes del Resumen (ya está Mis relojes).
- Fusionar: Análisis + Informes (botón "Exportar"); 8 pestañas en 4; coste por uso en barras de uso.
- Esconder: tarjeta IA "Redactar resumen" (menú); 6 CSV en "Exportar datos..."; razones de salud; historial de valoraciones; importación en Ajustes.

## Resumen propuesto
1. Valor 78.300 € · +2,0 % este año
2. Para hacer (máx. 3, cada uno con su botón)
3. Hoy llevas: Aquaracer [cambiar]
4. Gráfica compacta con selector
5. "+3200 € desde la compra · 7 relojes"
