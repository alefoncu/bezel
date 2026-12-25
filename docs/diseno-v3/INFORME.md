# Rediseño v3 de Bezel: «Catálogo»

## Crítica

Cinco agentes revisaron todas las pantallas (claro, oscuro y ventana mínima) y el código. La app no tiene roles de usuario, así que cada uno actuó como un tipo de experto o de usuario.

| Informe | Perfil | Nota |
|---|---|---|
| [01](informes/01-direccion-de-arte.md) | Dirección de arte | 5,5 |
| [02](informes/02-macos-interaccion.md) | macOS e interacción | 5 (aspecto 7,5, funcionamiento 4,5) |
| [03](informes/03-usuario-nuevo.md) | Usuario nuevo | sin nota global |
| [04](informes/04-coleccionista.md) | Coleccionista con 25 relojes | sin nota global |
| [05](informes/05-detalle-accesibilidad.md) | Detalle y accesibilidad | sin nota global |

### En lo que coinciden

- **Aspecto:** todo son cajas azul marino del mismo peso y el reloj no manda. El dibujo de los relojes sin foto parece de juguete.
- **Funcionamiento:** «Cambiar» no cambia el reloj, «pendientes» se cuenta de tres formas, la barra lateral no responde durante una búsqueda, las sesiones de medición no se abren y hay menús que actúan sobre relojes que no se ven.
- **Coherencia:** dos azules, fondos distintos por pantalla, títulos que saltan, contraste bajo en el texto secundario y textos en inglés.

## Dirección elegida

Cada pantalla es una página de catálogo. **Si no es un reloj o un control, no lleva caja.**

- Claro: papel `#FBFBF9` y tinta `#12161F`. Oscuro: grafito `#0F1013` en lugar de azul marino.
- El azul (`#1F3F99` / `#93AAFF`) queda para acción, datos y selección.
- Cada reloj sobre una lámina lisa, clara también en oscuro. Sin foto: dibujo técnico de línea.
- New York solo en nombres y títulos; cifras en SF Pro tabular; referencias en SF Mono.

Maquetas (Claude Design, privadas): https://claude.ai/artifact/J53WGq7PhbnpH48mbCqELQ

## Fuera de este cambio

Son funciones nuevas que piden datos nuevos; conviene decidirlas antes:

- **Venta** con precio, fecha y comprador, y resultado realizado.
- **Sección de seguro** y PDF ampliado (fotos propias, justificantes, avisos).
- **Ronda de medición** de varios relojes seguidos.
- **Deshacer** general (⌘Z).

## Hecho en la app

- Paleta, tipografía y lámina nuevas; filas separadas por líneas finas en lugar de cajas.
- **Hoy:** fecha como título, reloj grande, «Cambiar de reloj» sustituye de verdad el de hoy, y los pendientes se cuentan igual que en la barra lateral y en Cuidado.
- **Relojes:** galería con orden elegible y selección múltiple; lista con importes alineados.
- **Ficha:** foto fija a la izquierda y página a la derecha; acciones según el estado (deseado, en colección, vendido).
- **Resto:** Cuidado con columna de fecha, medición, estadísticas, documentos, deseados, búsqueda, comparador, formularios y ayuda.
- Traducciones nuevas al español y datos de ejemplo traducidos.

## Verificación

- 240 pruebas en 27 suites, todas en verde, y la app compila.
- Revisadas con capturas en claro: Hoy, Relojes (galería y lista), ficha (cuatro pestañas y deseado), Cuidado, Estadísticas, Documentos, Deseados, Búsqueda, Ajustes, Ayuda, vacío y las hojas de alta, edición, medición, servicio, valoración y comparación. En oscuro solo unas pocas, al principio de los cambios.

## Revisión final en pantalla

Con el Mac desbloqueado se han visto los últimos arreglos, el modo oscuro, la ventana mínima (820 × 520), la búsqueda y el estado vacío. De ahí salieron dos correcciones más: la referencia se cortaba en la lista y la galería recortaba la barra lateral en la ventana mínima.

## Probado a mano (con datos de ejemplo)

Ventana de un reloj suelto (archivar, devolver a la colección, pedir confirmación al eliminar), búsqueda con teclado, abrir una sesión de medición y borrar una lectura, ocultar valores y reabrir la ventana desde la barra de menús.

Corregido: la ventana suelta no ofrecía archivar, vender, restaurar ni eliminar, y sus menús no respondían; al ocultar valores se difuminaba el título «Relojes».

## Sin comprobar

VoiceOver. Al ocultar valores, los porcentajes de Estadísticas siguen visibles.

El texto secundario usa el gris del sistema (con el color global, los botones salían gris oscuro), con menos contraste que el previsto.

Corregido después: la hoja de medición cabe en la ventana mínima; la tabla de documentos, en ventana estrecha, muestra el tipo como icono y no se desplaza en horizontal; las miniaturas enseñan la parte de arriba de la página.
