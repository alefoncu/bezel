# Bezel: plan de acción de diseño

22 de diciembre de 2026 · 19 revisores y 1 verificador · nota media **4,5 / 10**

Maquetas navegables (Claude Design, privadas): https://claude.ai/artifact/Q59EjxTTMy1jVWqcrLTdum

![Las cuatro pantallas propuestas](maquetas.png)

## Diagnóstico

No es un problema de estilo, es de **jerarquía y repetición**.

- Lo único accionable ("Atención") va quinto en el Resumen. A 1280×800 se ven dos filas cortadas; en la ventana mínima, ninguna.
- 8 destinos, 8 pestañas por reloj, inspectores y ventanas aparte para los mismos datos.
- El valor, la ganancia, la marcha y el último uso se pintan en entre 4 y 8 sitios cada uno.
- Casi todo es "etiqueta gris + cifra" con el mismo peso.

## La regla nueva

Cada pantalla contesta, en este orden:

1. **¿Tengo que hacer algo?** (con el botón al lado)
2. **¿Cómo está?** (una cifra grande, no siete)
3. **El detalle**, solo si lo pido.

## Estructura propuesta

| Hoy | Propuesto |
|---|---|
| Resumen, Análisis | **Hoy** (el análisis queda tras "Ver evolución") |
| Mis relojes, Colección soñada | **Relojes**, con filtro Míos · Deseados · Vendidos |
| Medición, Mantenimiento | **Cuidado**: una lista de tareas |
| Documentos | Pestaña "Archivo" de la ficha; lo que falta, avisado en Cuidado |
| Informes | Menú Archivo › Exportar; copias en Ajustes |

Ficha del reloj: de 8 pestañas a 4 (**Resumen, Valor, Cuidado, Archivo**). Se abre con un clic en la misma ventana.

## Fases

Tamaño: P pequeño, M medio, G grande.

### Fase 0 · Fallos reales ✅ hecha


| Fallo | Tam. |
|---|---|
| "Sorpréndeme" de la barra de menús marca un reloj como usado hoy sin preguntar (`MenuBarContent.swift:43`) | P |
| "Quitar foto" de la cabecera borra sin confirmar (`WatchDetailView.swift:142`) | P |
| La Ayuda y Ajustes dicen que no se consulta ni envía nada, pero la app consulta precios a Dials cada 15 min (`HelpView.swift`, `RootView.swift`) | P |
| Español e inglés mezclados: avisos, ficha, ⌘K, Ayuda, rangos 1Y/ALL | M |
| "Ocultar valores" no tapa los eventos de valoración ni el precio de compra del historial | P |
| Importar varios documentos aplica el mismo tipo a todos | P |
| La notificación de precio objetivo solo salta al guardar el reloj deseado, no al cambiar el precio | P |
| La "copia completa" no incluye fotos ni documentos: renombrarla mientras no los incluya | P |
| Al añadir un reloj no se abre ni se selecciona | P |

### Fase 1 · Hoy y cabecera de la ficha ✅ hecha

- Hoy: máximo 3 tareas con botón, "Hoy llevas", valor en una línea. (M)
- Quitar rejilla de métricas repetidas, tarjeta de IA, saludos y galería duplicada. (P)
- Ficha: foto, nombre, aviso con botón y 3 bloques (Valor, Precisión, Uso) en lugar de 7 métricas. (M)
- Botones visibles "Usar hoy" y "Medir". Avisar de una medición a medias. (P)

### Fase 2 · Cuidado ✅ hecha

- Lista "Ahora / Próximos 90 días" con motivo y botón, en lugar de la tabla de 7 columnas. (M)
- "Marcar como hecha" desde la lista. (P)
- Relojes sin historial plegados en una sola línea. (P)
- Formulario de servicio: 4 campos y "Más detalles". (M)

### Fase 3 · Navegación ✅ hecha

- De 8 destinos a 3 y de 8 pestañas a 4. (G)
- Ficha en la misma ventana; retirar los inspectores de reloj **después** de mover allí los motivos de atención. (M)
- Barra superior: buscar y "Añadir reloj". Fuera la varita y el botón de inspector. (P)

### Fase 4 · Recorte ✅ hecha

Se conservan el sugeridor de reloj de Atajos y de los widgets.

Ver la tabla de abajo. (M)

### Fase 5 · Flujos ✅ hecha

- Alta: buscador de catálogo dentro de la propia hoja. (M)
- Un "Guardar copia" (con contraseña opcional) y un "Restaurar", con fotos y documentos. (G)
- Un único PDF para el seguro, con valor asegurado y sin ganancias. (M)
- Franja "faltan papeles en N relojes". (P)

## Qué descartar: necesita tu decisión

| Función | Propuesta | Por qué |
|---|---|---|
| Resumen redactado con IA | Eliminar | Repite en prosa las cifras que tiene encima |
| Touch Bar (~450 líneas con sus tests) | Eliminar | Hardware retirado, duplica acciones |
| Saludos rotativos | Eliminar | Ruido |
| "Sorpréndeme" | Eliminar (o solo en menú, confirmando) | Ocasional; hoy además falsea el historial |
| Rejilla de métricas y galería del Resumen | Eliminar | Duplicadas |
| Inspectores de reloj | Eliminar en la fase 3 | Repiten la ficha |
| 4 de los CSV (mediciones, documentos, propiedad, mantenimiento) | Eliminar | Quedan colección y seguro |
| Comparar relojes | Esconder en menú contextual | Uso puntual |
| Importar de Chrono24 | Esconder, no borrar | Recién añadido |
| Análisis por posición, medias, historial de valoraciones | Plegar | El coleccionista avanzado los usa |
| ⌘K | Que enfoque la búsqueda única | Hay dos buscadores |
| Widgets | Sin tocar | Hoy ni se compilan |

**No quitar:** marcha con confianza y tendencia, historial de servicio, datos de compra, documentos, fotos, PDF para el seguro, copia cifrada, ocultar valores.

## Precauciones al implementar (del verificador)

- No borrar ni renombrar casos de tipos de documento: los datos guardados y las copias dejarían de leerse. Solo ocultarlos en el selector.
- "Estado al comprar", hora de uso, alerta de cambio y prioridad: se quitan de la pantalla, el campo se conserva.
- El CSV "Resumen de la colección" lo relee el importador; traducir sus cabeceras obliga a ampliar los alias.
- Una copia con archivos necesita formato nuevo que siga restaurando los JSON antiguos.
- Quitar secciones obliga a actualizar tests (número de secciones, menú Añadir, Touch Bar).

## Alcance y límites

- Las capturas salen de una copia temporal con datos de ejemplo. La barra lateral y algunos materiales no se capturaron bien.
- Nadie usó la app con el ratón: los recuentos de clics salen del código.
- Las maquetas son una propuesta de jerarquía, no el diseño final; las fotos de reloj son un icono.
- Los informes pueden contradecirse entre sí o exagerar. Donde choquen, manda `informes/20-verificacion.md` y este plan.

## Informes

| Informe | Nota |
|---|---|
| [01 Resumen](informes/01-resumen.md) | 4,5 |
| [02 Navegación](informes/02-navegacion.md) | 4 |
| [03 Mis relojes](informes/03-mis-relojes.md) | 5 |
| [04 Cabecera de ficha](informes/04-ficha-cabecera.md) | 4 |
| [05 Pestañas de ficha](informes/05-ficha-pestanas.md) | 4 |
| [06 Medición](informes/06-medicion.md) | 4,5 |
| [07 Mantenimiento](informes/07-mantenimiento.md) | 4,5 |
| [08 Documentos](informes/08-documentos.md) | 5,5 |
| [09 Colección soñada](informes/09-sonada.md) | 5 |
| [10 Análisis](informes/10-analisis.md) | 4 |
| [11 Informes y copias](informes/11-informes.md) | 3,5 |
| [12 Alta de reloj](informes/12-alta.md) | 5 |
| [13 Ajustes y Ayuda](informes/13-ajustes.md) | 4 |
| [14 Funciones secundarias](informes/14-extras.md) | 4,5 |
| [15 Usuario nuevo](informes/15-novato.md) | 4,5 |
| [16 Jerarquía visual](informes/16-jerarquia.md) | 4,5 |
| [17 Textos e idioma](informes/17-textos.md) | 4 |
| [18 Recorte de producto](informes/18-recorte.md) | 4 |
| [19 Coleccionista avanzado](informes/19-coleccionista.md) | 6 |
| [20 Verificación](informes/20-verificacion.md) | — |
