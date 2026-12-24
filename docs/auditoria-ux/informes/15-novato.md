# 15 · Usuario nuevo sin paciencia (test de 5 segundos)

**Nota: 4,5/10.** La app parece un panel financiero con ocho puertas. Cada pantalla enseña datos, pero casi ninguna dice "haz esto". La excepción buena es el estado vacío (NoWatchesView: tres caminos claros) y la hoja SYNC.

## Test por pantalla
| Pantalla | Qué entiendo | Qué hago primero | Dónde me pierdo |
|---|---|---|---|
| Resumen | Tengo 78.300 € | Nada: miro | "Atención" (lo urgente) está bajo el scroll, tras gráfico de 220 pt, 4 cifras y la tarjeta de resumen IA |
| Mis relojes | Mis relojes (la mejor) | Clic en uno | "-27,9 % +8,3 s/día" sin etiqueta |
| Colección deseada | Lista de deseos | Nada | "above target" en inglés; ¿bueno o malo? |
| Medición | Un número grande | Dudo; el botón está gris, a la derecha | "Atención" con 4 viñetas que se contradicen: "dentro de ±15", "estable", "ha cambiado" |
| Mantenimiento | Tabla | No sé | 7 columnas; "Desconocido" 4 veces junto a "Excelente" |
| Documentos | Archivos | Entendible | "4 documents" |
| Estadísticas | Muro de cifras | Nada | Repite Resumen; uso, coste por uso... |
| Informes | 9 botones de exportar | No sé cuál | Jerga CSV/JSON |
| Ficha | El reloj | ¿8 pestañas? | 7 métricas iguales + pestaña Resumen que solo lista fechas |

## Qué se ve primero vs qué debería
Ahora: valor de mercado y gráfico. Debería: 1) qué requiere mi atención, 2) qué me pongo hoy, 3) cuánto vale (una línea).

## Problemas por gravedad
**Alta**
1. `OverviewView.swift`: orden header, gráfico, rejilla, IA, Atención. La única acción queda invisible a 1280x800. Subir Atención bajo la cifra; gráfico a ~140 pt.
2. Idioma mezclado: "Full service for… is due dentro de 4 semanas", "above target", "4 documents", "57 days", "7 of 90 days", "Days Worn This Year", "Purchase Date", "Open Resumen" (acciones rápidas). Un novato piensa que está rota. Localizar con plurales.
3. Ficha (`WatchDetailView`): 7 métricas sin jerarquía, luego 8 pestañas. La pestaña Resumen (`WatchOverviewTab`) es un registro de 8 fechas. Cabecera: valor + una línea de estado ("Revisión en 4 semanas") + botón "Usar hoy". Pestañas a 4: Resumen, Valor, Estado (Medición+Servicio), Archivo (Documentos+Fotos+Detalles+Historial).
4. Barra: iconos sin texto (+, check, varita, panel). Con la varita nadie adivina "Sorpréndeme/Comparar"; el check no se lee como "Usar hoy". A ancho mínimo colapsan en ">>". Dejar "Añadir reloj" y "Hoy llevo…" con texto; varita fuera.

**Media**
5. Nombres incoherentes: barra "Coleccion sonada" según el encargo vs "Colección deseada" en el catálogo; "Análisis" vs título "Estadísticas". Unificar ("Deseos", "Estadísticas").
6. Mantenimiento: ordenar en dos bloques, "Toca hacer" (3) y "Sin datos" (plegado, con "Añadir último servicio"). Quitar columnas "Tiempo desde el servicio", "Estado de medición", "Prueba de agua". "Desconocido" -> "Sin datos".
7. Medición: una frase de veredicto ("Atrasa/adelanta 8,3 s/día, va a más: revísalo") y botón prominente; las viñetas, plegadas. "± 0,1 · confianza Alta" al detalle.
8. Tarjetas de Mis relojes: quitar referencia y s/día; % con "vs. compra" y color.

## Quitar / fusionar / esconder
- Fusionar Estadísticas dentro de Resumen ("Ver más"): repiten relojes, valor, invertido, ganancia.
- Informes fuera de la barra: menú Archivo > Exportar/Importar; dejar PDF para seguro y copia de seguridad.
- Eliminar la tarjeta "Redactar resumen" (repite en prosa las cifras ya visibles) y "Sorpréndeme".
- Documentos: fuera de la barra o bajo Archivo; ya está en la ficha.
- Medición: esconder en la ficha, con entrada en barra solo si hay sesiones.
- Resumen: quitar rejilla de 4 cifras (dos duplican la cabecera) y la galería (duplica Mis relojes).
- Acciones rápidas: quitar las "Open X".

## Propuesta
Barra (3): **Hoy**, **Relojes** (con filtro Tengo/Deseo), **Cuidado** (avisos, servicio y medición). Ajustes abajo.

Pantalla Hoy, sin scroll:
1. "Hoy llevas: TAG Aquaracer" [Cambiar]
2. "3 cosas pendientes": filas cortas con botón ("Programar", "Medir"). Ej. "Speedmaster · revisión en 4 semanas".
3. "78.300 € · +2 % este año" + minigráfico; clic abre Estadísticas.

## Dudas de captura
La barra lateral en blanco, el texto negro de la tarjeta IA y el hueco del gráfico de marcha pueden ser artefactos; no los puntúo.
