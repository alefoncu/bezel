# 18. Recorte de producto

**Veredicto.** Bezel no tiene un problema de estilo, tiene un problema de repetición: 9 destinos, 8 pestañas y los mismos 5 datos pintados en 4 a 8 sitios. Se puede quitar cerca de un tercio de la superficie sin perder nada que un coleccionista use a diario. **Nota: 4/10.**

**Se ve primero** (Resumen, 1280x800): saludo, 78.300 €, una gráfica enorme y cifras que repiten el 78.300. **Debería verse primero:** valor y variación en una línea, "Qué hacer ahora" (3 avisos con botón), "Qué llevas hoy" y los relojes. Hoy "Atención" queda fuera de pantalla.

## Problemas por gravedad

**Alta**
1. Resumen (`OverviewView.swift`): lo accionable va 5.º, tras gráfica, rejilla y tarjeta IA. Subir Atención bajo la cifra y bajar la gráfica a ~120 pt.
2. Estadísticas repite Resumen: Relojes, Valor, Invertido y Ganancia idénticos (`InsightsView.swift`).
3. Ficha: 7 métricas de cabecera + 8 pestañas. "Último uso" sale dos veces en la misma pantalla; "Actividad reciente" son las 6 primeras filas de Historial; en Valor, 6900 € aparece en cabecera, gráfica, "Valor de mercado" e historial.
4. Historial: decenas de filas "Estimated value" automáticas entierran la inspección y el seguro. Excluir valoraciones por defecto.
5. Mantenimiento: 7 columnas; 4 de 7 relojes "Desconocido" y 6 "Nunca registrado". Dos columnas "Atención/Excelente" que se contradicen. Dejar Reloj, Estado, Próxima acción.

**Media**
6. Barra de herramientas con + , usar hoy, varita, inspector y buscador, más ⌘K y Touch Bar: tres sistemas de acciones.
7. Informes es una pantalla entera con 9 botones para algo anual; la copia está además en Ajustes.
8. Textos en inglés en Atención, ⌘K ("Open Resumen"), historial y días.
9. `sec-timing-full`: la gráfica de marcha aparece aplastada a la izquierda (puede ser artefacto de captura).

## Datos repetidos
| Dato | Dónde |
|---|---|
| Valor total / invertido / ganancia | Resumen (cifra y rejilla), Estadísticas, resumen IA, widget |
| Valor y % por reloj | tarjeta, inspector, cabecera, Valor, Actividad, Historial, Estadísticas |
| Marcha s/día | tarjeta, cabecera, inspector, pestaña, sección Medición, Mantenimiento, Historial, Estadísticas |
| Próximo recordatorio | Atención, cabecera, Servicio, Mantenimiento, inspector, Estadísticas |
| Último uso | cabecera, Resumen de ficha, inspector, lista |

## Inventario (coste: S <1 día, M 1-3, L >3; líneas aproximadas)

**Mantener:** alta/edición con catálogo (form 194 + picker 92), galería, lista, búsqueda, usar hoy, valoración automática, gráfica de valor, medición SYNC, servicio y recordatorios, documentos, fotos, PDF para seguro, copia cifrada y restaurar, importar CSV, ocultar valores, barra de menús (53), Spotlight (44), lectura de factura (aparece solo en su contexto).

**Fusionar**
| Función | En | Coste |
|---|---|---|
| Estadísticas (247+130) | Resumen ("Ver análisis"): solo uso y mejor/peor | M |
| Colección soñada | Mis relojes, filtro "Deseados" junto a "En colección" | M |
| Sección Medición | pestaña de ficha y botón "Medir" | M |
| Sección Mantenimiento + Atención | "Pendientes" | M |
| Pestañas Medición + Servicio | "Cuidado" | S |
| Pestañas Documentos + Fotos | "Archivo" | S |
| Detalles e Historial | plegables al final de Resumen | S |
| Copia JSON de Informes y Ajustes | un solo sitio (Ajustes) | S |

**Esconder**
| Función | Destino | Coste |
|---|---|---|
| Sección Informes | Archivo > Exportar… (hoja) | S-M |
| Chrono24 (99+157) | menú Archivo (ya está) y vacío inicial | S |
| Análisis por posición (62+64) | plegado, solo con 2+ posiciones | S |
| Comparar (105) | menú contextual con 2 seleccionados | S |
| Coste por uso, composición, adquisiciones | "Ver análisis" | S |
| Valor asegurado, confianza, ± | detalle / ayuda emergente | S |
| Historial de valoraciones | plegado | S |

**Eliminar**
| Función | Motivo | Coste / ahorro |
|---|---|---|
| Resumen IA (`CollectionSummaryCard` + narrador) | redacta las cifras que están encima; pide clic y lectura | S, ~100 |
| Saludos rotativos (`DailyGreeting`) | ruido; dejar solo "Hoy llevas X" con botón | S, ~30 |
| "Sorpréndeme" (hoja 86 + picker) | juguete; quita la varita. Conservar el intent si se quiere | S, ~110 |
| Touch Bar (367+86) | hardware retirado; duplica acciones; borrar `NativeTouchBarTests` | S, ~450 |
| Fondo con foto (`HeroBackdrop` 107) | compite con la cifra | S |
| 4 de 6 CSV (mediciones, documentos, propiedad, mantenimiento) | dejar Colección y Seguro | S |

**A decidir con datos de uso:** widgets (~220 líneas) y ⌘K (157). Mantenerlos no abruma porque no ocupan pantalla; no recortarlos por ahora.

## Pantalla ordenada

Barra lateral (4 en vez de 9): **Inicio · Relojes · Pendientes · Documentos**, y Ajustes.

Inicio:
1. 78.300 € · +2,0 % último año
2. Pendientes (máx. 3), cada uno con su botón
3. Hoy llevas: TAG Aquaracer [Cambiar]
4. Relojes (fila de fotos)
5. Gráfica pequeña y "Ver análisis"

Ficha (4 pestañas en vez de 8): cabecera con foto, nombre, **valor**, **próxima acción** y botón "Usar hoy"; pestañas Resumen · Valor · Cuidado · Archivo.

Orden de trabajo: (1) eliminar y esconder, 1-2 días; (2) reordenar Resumen y cabecera, 1 día; (3) fusionar pestañas y barra lateral, 3-4 días (`AppSection` se persiste: migrar el valor de arranque; revisar tests de ⌘K y Touch Bar).
