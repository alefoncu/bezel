# 02. Arquitectura de información global

**Nota: 4/10.** La app está organizada por tipo de dato (valor, marcha, servicio, papeles, estadísticas) y no por lo que el usuario quiere hacer. Hay 8 destinos, 8 pestañas, un inspector, ventanas aparte, dos buscadores y la barra de menús para una colección de 7 relojes.

## Qué se ve primero y qué debería verse

- **Ahora:** "Resumen" abre con el valor, un saludo, un gráfico enorme, 4 cifras (una repite el valor) y una tarjeta de IA. "Atención", lo único accionable, queda cortado abajo (`sec-overview`) y a tamaño mínimo ni aparece (`min-overview`).
- **Debería:** 1) qué requiere acción, 2) "¿qué llevo hoy?" con un clic, 3) valor total en una línea, con el gráfico secundario.

## Problemas por gravedad

### Alta
1. **La ficha no está en la ventana principal.** Un clic solo selecciona (`WatchGalleryView.swift`); la ficha exige doble clic y abre otra ventana. Nada lo indica. *Solución:* un clic abre la ficha dentro de la ventana (NavigationStack con "Atrás"); "Abrir en ventana nueva" queda en menú contextual y ⇧⌘O.
2. **Tres niveles de detalle del mismo reloj.** El inspector (`WatchInspectorView.swift`, unos 13 campos) repite la ficha pese a su comentario "not a copy", y hay variantes para sueño, mantenimiento y documentos. *Solución:* eliminar los inspectores de reloj.
3. **Secciones solapadas.** Resumen y Estadísticas repiten relojes, valor, invertido y ganancia. Mantenimiento tiene la columna "Estado de medición", que también es Medición y la ficha. Documentos existe como sección y como pestaña. *Solución:* 3 destinos (abajo).
4. **"Informes" no es un destino.** Son 10 botones de exportar, importar y restaurar (`sec-reports-full`), y la copia completa está además en Ajustes > Datos (`SettingsView.swift`). *Solución:* Archivo > Exportar / Importar, y copias solo en Ajustes.
5. **8 pestañas en la ficha**, precedidas de 7 métricas sin jerarquía (`watch-overview`). "Resumen" solo muestra el registro de uso. *Solución:* 4 pestañas.

### Media
6. **Toolbar inestable:** "Mis relojes" tiene 7 controles (+, uso, varita, inspector, filtro, vista, búsqueda); Análisis, 2. A ancho mínimo se desbordan en "»". La varita esconde "Sorpréndeme" y "Comparar". *Solución:* fija, con "+", "Hoy llevo" y búsqueda.
7. **El botón de inspector sale en todas las secciones**, también en Resumen, Estadísticas, Informes y la búsqueda, donde solo dice "Sin selección" (`search`, `RootView.MainToolbar`).
8. **Dos buscadores:** el campo de la toolbar y ⌘K (`QuickActionsSheet.swift`), que lista 14 o más comandos antes de los relojes. *Solución:* uno solo; ⌘K enfoca la búsqueda.
9. **Acciones repetidas:** marcar uso está en toolbar, barra de menús del sistema, inspector, ficha, menú contextual, menú Reloj, ⌘K y Touch Bar. "Añadir reloj" y "Añadir deseado" se duplican en Archivo y Reloj (`AppCommands.swift`). El menú "Medición" tiene rango de menú principal para 3 comandos.
10. **"Añadir" cambia de significado por sección** (`addMenuActions`), y en Resumen mezcla "Iniciar medición", que ahí queda deshabilitado sin reloj seleccionado.
11. **Medición** es una ficha de un reloj disfrazada de sección, con selector en la toolbar (`TimingView.swift`).

### Baja
12. "Ajustes" fijo en la barra lateral duplica ⌘, (no es habitual en macOS).
13. Mezcla de idiomas: "Open Resumen" en ⌘K (`"Open \(section.title)"`), "4 documents" (`DocumentsView.swift`), "Full service… is due" en Atención.
14. Nombres distintos para lo mismo: "Colección soñada", "Colección deseada", "reloj deseado".

(La barra lateral en blanco y los textos negros sobre fondo oscuro los trato como artefactos de captura.)

## Estructura mínima

**Barra lateral: 3 destinos, sin cabeceras de grupo**

| Destino | Absorbe |
|---|---|
| **Hoy** | Resumen + Atención + uso |
| **Relojes** | Mis relojes + Deseados + Archivados (un filtro segmentado) + comparar |
| **Cuidado** (con contador) | Mantenimiento + Medición (botón "Medir" por fila) |

- Documentos: pestaña de la ficha; la búsqueda global ya cubre lo transversal (`GlobalSearch.swift` indexa documentos).
- Estadísticas: se elimina como destino; "más usado" y "sin usar" van a Hoy; el resto a un "Ver más".
- Informes: menú Archivo y Ajustes.

**Ficha: 4 pestañas**
1. **Resumen:** foto, nombre, una línea de estado, valor y próxima acción. Botones "Hoy lo llevo" y "Medir". Detalles plegados al final.
2. **Valor**
3. **Cuidado:** Medición + Servicio.
4. **Archivo:** Documentos + Fotos.

Historial pasa a enlace "Ver todo el historial".

**Toolbar:** `[Atrás] Título ... [Hoy llevo ▾] [+] [Buscar ⌘K]`

**Menús:** Archivo (Nuevo, Importar, Exportar), Ver (3 destinos, galería/lista, ocultar valores), Reloj (todo lo del reloj, incluida medición).

## Pantalla "Hoy" propuesta

```
Requiere atención (3)
  Hublot · marcha cambiada            [Medir]
  Omega · revisión en 4 semanas       [Ver]
  Rolex Datejust · prueba de agua     [Ver]

Hoy llevas: TAG Heuer Aquaracer       [Cambiar]

78.300 €   +2,0 % último año          [Ver evolución >]

Tus relojes (fila de fotos)
```

Cada línea de atención, máximo 6 palabras y un botón. Sin tarjeta de IA.

## Quitar, fusionar, esconder

- **Eliminar:** inspectores de reloj, destino Informes, menú varita, botón Ajustes lateral, tarjeta "Redactar resumen".
- **Fusionar:** Medición y Mantenimiento; Resumen y Estadísticas; Deseados en Relojes; 8 pestañas en 4; ⌘K con la búsqueda.
- **Esconder:** Sorpréndeme (solo menú), Comparar (aparece al seleccionar 2 o más), Archivados (filtro), Historial.

**Orden de ejecución:** 1) ficha en la ventana y adiós inspector; 2) barra de 3 destinos; 3) Atención arriba; 4) 4 pestañas; 5) limpieza de toolbar y menús.
