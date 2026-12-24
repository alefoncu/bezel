# 19 · Coleccionista avanzado

## Veredicto (nota 6/10)
El núcleo de datos es bueno y no debe recortarse. El fallo es el orden: las tres tareas diarias (poner reloj, medir, ver qué toca) están repartidas entre barra de herramientas, menús contextuales y scroll, mientras el valor de mercado, que cambia poco, se lleva la primera pantalla.

## Se ve primero / debería verse primero
- Hoy (Resumen, 1280x800): 78.300 €, gráfica, cuatro métricas y la tarjeta de texto por IA. "Atención" queda cortada abajo.
- Debería: reloj de hoy con botón, mediciones pendientes, avisos (máx. 3) y después el valor.

## Tres tareas diarias (clics contados en código y capturas)
1. **Poner reloj**: 2 clics (menú de la marca de verificación o barra de menús), solo en Resumen y Mis relojes; 3 desde otra sección. Está bien.
2. **Tomar una medición**: 7 desde otra sección (Medición, abrir selector, elegir, Iniciar, SYNC, Guardar, Listo); 6 desde Mis relojes (sección, clic derecho, Iniciar, SYNC, Guardar, Listo). Objetivo: 3 (Medir reloj de hoy, SYNC, Guardar).
3. **Ver qué toca y resolverlo**: 0 clics pero con scroll; al pulsar un aviso solo se selecciona el reloj en Mis relojes. Registrar el servicio pide además clic derecho + "Añadir servicio" (3 clics antes de escribir nada). Objetivo: 1.

## NO quitar (y por qué)
- Marcha ± incertidumbre y confianza: sin ellas +3,7 s/día no es fiable.
- Gráfica de marcha, tendencia 90 días vs año y análisis por posición (con posición nocturna): detectan la avería y es lo que una libreta no da.
- Tabla de mediciones crudas: auditoría de errores de pulsación. Plegada, no eliminada.
- Instrucción y SYNC del diálogo de medición: ya es la mejor pantalla.
- Referencia, calibre, año, caja/papeles, número de serie: identidad, seguro, reventa.
- Precio y fecha de compra, historial de valor, origen de cada valoración ("Datos de ejemplo").
- Historial de servicio con facturas, prueba de estanqueidad, documentos, recordatorios.
- Registro de uso con día pasado y varios relojes al día.
- Copia cifrada y exportación CSV/PDF.
- ⌘K, barra de menús, tabla ordenable.

## Problemas por gravedad

**Alta**
1. Sesión de medición abierta invisible. La medición exige volver horas o días después, pero `AttentionService` no tiene ese aviso y la barra de menús (`MenuBarContent`) no la muestra; la tarjeta "Sesión en curso" está dentro de `WatchTimingPanel`, bajo gráfica y medias. Solución: aviso nº 1 en Resumen y en barra de menús, "Omega: segunda medición pendiente (hace 2 d) · Medir".
2. No hay "Medir" rápido. En Resumen, "+ > Iniciar sesión" está deshabilitado sin selección (`canPerform(.startTimingSession)`), y con una selección oculta heredada apuntaría a ese reloj. Medición abre por defecto el primer reloj con sesiones por marca (Hublot), no el que se lleva. Solución: botón "Medir" junto a "Usar hoy" y en barra de menús; defecto = sesión activa > reloj de hoy > último medido.
3. Avisos sin acción (`OverviewView.attentionSection`). Solución: botón por fila (Registrar servicio, Medir, Valorar) y bloque arriba, antes de la gráfica.

**Media**
4. Medición: con 4 líneas de salud (3 dicen que todo va bien), la sesión activa queda bajo gráfica y medias. Orden: sesión activa, marcha + estado, el único motivo de alerta, gráfica; checks correctos plegados.
5. Ficha: 7 métricas + 8 pestañas antes del contenido; "Último uso" aparece dos veces; Uso lista 8 fechas completas antes de actividad y notas. Dejar valor, marcha y próximo aviso; uso en 1 línea + 3 fechas.
6. Tarjetas de Mis relojes: "-27,9 % +8,3 s/día" en gris sin etiqueta, y no marcan quién se lleva hoy ni quién pide atención (Hublot). Añadir dos insignias; quitar referencia o % de la tarjeta.
7. Mezcla de idiomas que frena la lectura: "Full service… is due dentro de 4 semanas", "Estimated value", "7 of 90 days", "Open Resumen" en ⌘K (`AttentionService`, `QuickActionCatalog`).

**Baja**
8. Mantenimiento: "Nunca registrado", "Nada previsto", "Desconocido" repetidos tapan las 3 filas que importan. Usar "—".

Posibles artefactos, no verificados: gráfica de marcha comprimida en `sec-timing`, inspector en blanco.

## Quitar / fusionar / esconder
- Eliminar: "Valor estimado" duplicado en las métricas de Resumen; "Último uso" duplicado en la ficha.
- Fusionar: Historial y "Actividad reciente"; Resumen y Detalles de la ficha; "Usar hoy" y "Medir" en un bloque "Hoy".
- Esconder: tarjeta de resumen IA (a un menú); tabla de mediciones crudas y análisis por posición sin datos (desplegables); "Sorpréndeme" (fuera de la barra de herramientas); medias 30/90/365 (una línea).

## Resumen propuesto
1. **Hoy**: foto y nombre del reloj puesto · [Cambiar] [Medir]
2. **Pendiente** (máx. 3, con botón): sesión abierta, servicios, marcha anómala
3. **Valor**: cifra + cambio del periodo + ganancia total, etiquetados; gráfica de media altura
4. Relojes (tira de miniaturas)
