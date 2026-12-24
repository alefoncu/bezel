# Rediseño v2 de Bezel

## Cómo se ha revisado

Cuatro agentes actuaron como críticos, cada uno con un papel. Sus informes completos están en `informes/`:

- [Dirección de arte](informes/01-direccion-de-arte.md)
- [Normas de macOS](informes/02-hig-macos.md)
- [Usuarios coleccionistas](informes/03-usuarios.md)
- [Detalle y accesibilidad](informes/04-detalle-accesibilidad.md)

Las capturas del punto de partida están en `antes/` y las del resultado en `despues/`.

## Qué no gustaba y qué se ha hecho

| Crítica | Cambio |
|---|---|
| Fotos de reloj recortadas y sin presencia | Escenario iluminado detrás de cada reloj; reloj dibujado cuando no hay foto |
| Aspecto genérico y poco contraste en claro | Paleta azul en claro y oscuro (pedida por ti; sustituye al grafito y champán), tipografía serif para nombres y cifras |
| «Hoy» sin jerarquía y con acciones distintas a «Cuidado» | Reloj del día, valor de la colección y tareas con las mismas acciones en ambas pantallas |
| Barras de estadísticas que cruzaban los nombres | Gráfica rehecha |
| Textos en inglés (rangos, borrado, ejemplos) | Traducidos |
| En ventana pequeña se perdía el filtro y se cortaban nombres | Filtro dentro del contenido; botones que bajan de línea |
| Registrar un servicio desde un aviso abría «Inspección» | Abre el tipo del aviso y, al guardar, lo completa |
| No se podía marcar un reloj como vendido | «Marcar como vendido» en el menú del reloj; se recupera desde «Vendido» |
| No se veía el uso de un vistazo | Calendario de los últimos seis meses en Estadísticas |
| Medir era un reloj digital sin referencia | Esfera en la hoja de medición y botón SYNC grande |

## Pendiente

- No se programa ninguna notificación para recordar la segunda lectura de una medición.
- Al añadir un reloj desde el catálogo no hay confirmación visual de «¿es este?».
- Quedan algunas cadenas de VoiceOver en inglés y los datos de ejemplo (material, esfera, nombres de documentos) están en inglés.
- Las referencias Rolex no resuelven foto de catálogo; se muestra la esfera dibujada.

## Herramientas para revisar

Solo en compilaciones Debug: `BEZEL_SCREEN=<pantalla>` abre la app con datos de ejemplo en memoria, sin tocar tus datos. `scripts/capture.sh <app> <carpeta> <light|dark> [pantallas]` hace las capturas.

El estado anterior al rediseño está guardado en la referencia de git `refs/snapshots/pre-redesign`.
