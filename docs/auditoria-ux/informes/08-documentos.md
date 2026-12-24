# 08 · Documentos (sección global y pestaña de la ficha)

**Veredicto.** Es un explorador de archivos correcto, pero no un archivo de coleccionista: enseña ficheros (nombre, extensión, kB) y no contesta lo único que importa, "¿qué papeles me faltan de cada reloj?". No abruma por cantidad, sino por repetición y columnas sin valor.
**Nota: 5,5/10**

## Qué se ve primero y qué debería verse
- Hoy: cabecera de 5 columnas, nombre con el fichero repetido debajo, "4 documents" en inglés, un selector de tipo y muchas filas rayadas vacías.
- Debería: 1) qué falta (p. ej. "Datejust 41: sin factura de compra ni garantía"), 2) botón visible "Añadir documento", 3) documentos agrupados por reloj, 4) todo lo demás bajo demanda.

## Problemas

### Alta
1. **No hay noción de "lo que falta"** (`DocumentsView.swift`). Con los datos de ejemplo, el Datejust no tiene factura de compra ni garantía y el Speedmaster solo la valoración; nada lo dice. Solución: franja superior "Faltan papeles en N relojes", cada línea con "Añadir" y reloj y tipo ya elegidos. Solo factura de compra y garantía cuentan como esenciales.
2. **Importación múltiple clasifica mal** (`DocumentImportSheet.importFiles`). El tipo se deduce del primer fichero y se pasa a todos (`type: type`): soltar factura + garantía + foto guarda las tres como lo mismo. Solución: con varios ficheros, pasar `type: nil` por defecto ("Automático", el servicio ya usa `guessType` por fichero) o una fila por fichero con su tipo.
3. **Filtro sin resultados dice "No hay documentos"** (`DocumentBrowser.emptyState`). Con un tipo filtrado parece que se han perdido los archivos y ofrece importar. Solución: "Ningún documento de este tipo" + "Ver todos".

### Media
4. **Texto sin traducir**: "4 documents" (`DocumentsView.navigationSubtitle`). El mismo patrón está en la hoja de importación ("N documents") y en "N documents attached" (`WatchServiceTab.swift:171`). Solución: claves localizadas con plural.
5. **Columnas y líneas de relleno**: "Tamaño" (13 kB) no decide nada; el nombre original repite el nombre con ".pdf"; el icono de tipo sale en la columna Tipo y a veces en la miniatura. Solución: quitar Tamaño, mostrar el nombre original solo en la hoja de detalles.
6. **Ficha: tabla de 5 columnas para 1 documento** (`WatchDocumentsTab`). Altura mínima de 4 filas, así que queda un fichero y tres bandas vacías que parecen carga pendiente; título "Documentos" repetido bajo la pestaña "Documentos"; ayuda permanente sobre Espacio y arrastrar. Además la cabecera de 7 cifras empuja el contenido a media ventana. Solución: lista simple o miniaturas (tipo, fecha), sin cabecera de columnas, sin título ni pie; la instrucción solo en el estado vacío. Altura según filas reales (hoy `filas*36+44`, con tope de 10 y scroll anidado).
7. **Añadir está escondido** en la sección global: un "+" con menú de una sola acción (`AppAction.swift:67`) e icono sin texto. Solución: botón "Añadir documento" con texto.
8. **Fecha de importación = hoy** por defecto; una factura de 2024 queda fechada hoy y altera el orden. Solución: usar la fecha del fichero o la de compra del reloj si es factura/garantía. El reloj es obligatorio y sin sugerencia: preseleccionarlo si el nombre del fichero contiene marca, modelo o referencia.

### Baja
9. Ubicación: "Salud del reloj" no describe facturas ni seguros. Moverlo a "Colección".
10. El inspector (cerrado por defecto) repite tipo, fecha, reloj, tamaño y nombre original, que ya están en la tabla.
11. Nueve tipos para un coleccionista es mucho: factura de servicio e informe de servicio se confunden.

Nota sobre capturas: las miniaturas blancas son probablemente PDF de ejemplo casi vacíos, y las filas rayadas de la sección son el comportamiento nativo de `Table`; no las cuento como fallo en la vista global. Los nombres en inglés son datos de ejemplo. La barra lateral blanca es artefacto.

## Quitar / fusionar / esconder
- **Eliminar**: columna Tamaño; segunda línea con el nombre de fichero; título y pie de la pestaña de la ficha.
- **Fusionar**: "Factura de servicio" + "Informe de servicio" en "Servicio"; "Certificado" + "Documento de propiedad" en "Certificado/propiedad". "Fotografía" sobra (existe la pestaña Fotos): quitarla como tipo, migrando las existentes a "Otro".
- **Esconder**: filtro por tipo hasta que haya más de ~10 documentos; inspector de documentos (se puede eliminar: Vista rápida + "Editar detalles" bastan); "Mostrar en Finder" y "Reemplazar archivo" solo en menú contextual o si falta el fichero.

## Propuesta de pantalla
```
Documentos                                   [+ Añadir documento]  [Buscar]
----------------------------------------------------------------------------
! Faltan papeles en 2 relojes
  Rolex Datejust 41 · factura de compra, garantía            [Añadir]
  Omega Speedmaster · factura de compra, garantía            [Añadir]
----------------------------------------------------------------------------
Rolex Submariner Date                                             Completo
  [mini] Factura de compra          22 jun 2024
  [mini] Tarjeta de garantía        22 jun 2024
Omega Speedmaster Professional
  [mini] Valoración para seguro     22 jun 2026
Rolex Datejust 41
  [mini] Factura de servicio        22 jun 2025
```
Un clic selecciona, Espacio o doble clic abre la vista rápida, arrastrar sobre un reloj lo asigna directamente. La pestaña de la ficha es el mismo grupo de un solo reloj, con huecos punteados "Añadir factura" y "Añadir garantía".

Archivos: `Bezel/Features/Documents/{DocumentsView,DocumentBrowser,WatchDocumentsTab,DocumentImportSheet,DocumentInspectorView}.swift`.
