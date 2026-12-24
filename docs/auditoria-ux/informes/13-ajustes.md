# 13. Ajustes, Ayuda y barra de menús

**Nota: 4/10.** Ajustes son 7 pestañas para unos 12 controles; la Ayuda está en inglés y desmiente lo que la app hace con la red. La barra de menús es corta (bien), pero su contenido crece con la colección y tiene una acción que escribe datos sin avisar. No hay capturas de esta zona: todo sale del código, sin ejecutar la app.

## Qué se ve primero y qué debería verse
- Ajustes: se abre en General con moneda, sección inicial (8 opciones) e icono de menú, y arriba 7 iconos de igual peso. Debería verse: moneda, avisos, privacidad y copia de seguridad.
- Ayuda: cinco bloques de prosa y los atajos al final. Debería verse: cómo hacer las 4 tareas (añadir, marcar lo puesto, medir, guardar copia).
- Menú: la lista entera de relojes. Debería verse: qué llevo hoy y, si hay, el próximo aviso.

## Problemas por gravedad

### Alta
1. **Privacidad contradictoria.** `HelpView.swift`: "The app doesn't look prices up online" y "Nothing is sent to any server". `SettingsView.swift` (Notificaciones): "no market-data service is connected". `DataBackupSettingsView`: "Nothing is sent to any server". Pero Datos de mercado consulta Dials cada 15 min, activado por defecto (`RootView.MarketRefreshCoordinator`), y Privacidad dice que se envían referencias y divisas. Solución: un único texto verdadero ("Tus datos se guardan en este Mac. Para buscar precios y fotos, Bezel envía a Dials la referencia y la moneda") junto al interruptor, en Privacidad; corregir los otros tres.
2. **Ayuda en inglés.** `HelpView.block` recibe `String` y los cinco cuerpos se pasan sin `loc()`; solo títulos y atajos se traducen. Solución: localizarlos y reducir cada bloque a 1-2 líneas. En la misma línea, ⌘K muestra "Open Resumen", "Open Grand Seiko..." (`QuickActionsSheet.swift`, visto en sheet-quickactions) y "Hide or Show Values" no tiene traducción (`AppCommands.swift`).

### Media
3. **"Sorpréndeme" del menú marca el reloj como puesto al instante** (`MenuBarContent.surprise`), sin mostrar cuál ni deshacer; en el menú principal y la barra de herramientas "Sorpréndeme…" abre una hoja. Mismo nombre, efecto distinto. Solución: quitarlo del menú de barra.
4. **Menú de barra sin límite.** Un Toggle por cada reloj en posesión, orden alfabético: con 30 relojes es una columna enorme. Los errores salen como texto de menú. Solución: "Hoy: <reloj>" + 5 recientes + submenú "Otro reloj".
5. **"Abrir Bezel" solo hace `activate`**; si se cerró la ventana principal probablemente no la reabre (pendiente de probar). Solución: `openWindow(id:)` con id en el `WindowGroup`.
6. **Ajustes fragmentado y de texto largo.** Medición: un selector y un párrafo de manual. Datos de mercado: un interruptor y una fila "Proveedor: Dials" sin acción. Apariencia: dos controles. Notificaciones: tres secciones con dos pies; "Permiso" ocupa sitio aunque esté concedido. Solución: 3 pestañas; permiso solo si está denegado.
7. **Copia de seguridad confusa.** Dos exportaciones ("Exportar copia completa…" JSON sin cifrar, con números de serie y precios, y "Copia cifrada…"), más "Revisar o restaurar" escondido en la sección cifrada, aunque también abre JSON. El pie del JSON no avisa de que no lleva contraseña. Solución: un botón "Guardar copia…" con casilla "Proteger con contraseña" (marcada) y un botón "Restaurar copia…". Verificar qué fotos y documentos incluye y decirlo en una línea.

### Baja
8. Menú "Reloj": 13 elementos, repite "Añadir reloj" (ya en Archivo) y mezcla "Añadir reloj deseado", Sorpréndeme y Comparar. Menú "Medición" aparte para 3 órdenes. Archivo tiene "Importar desde Chrono24…", que choca con la Ayuda ("no marketplace") y no está en ⌘K.
9. La Ayuda no menciona Colección soñada, Mantenimiento, avisos ni copia cifrada, y dice "Full Backup" sin decir dónde. Sus atajos omiten ⇧⌘H, el principal para privacidad.

## Quitar, fusionar, esconder
- Eliminar: fila "Proveedor", párrafo de Medición, "Sorpréndeme" del menú de barra, "Abrir al iniciar" (abrir siempre en Resumen o la última sección).
- Fusionar: Apariencia + Medición en General; Datos de mercado en Privacidad; las dos exportaciones.
- Esconder: "Reducir animaciones" (el sistema ya lo cubre), "Mostrar carpeta de datos" bajo "Avanzado", submenú Medición dentro de Reloj.

## Propuesta ordenada
**Ajustes (3 pestañas)**
1. General: Moneda · Apariencia · Icono en la barra de menús · Posición de medición.
2. Avisos y privacidad: Recordatorios (+antelación) · Alertas de precio · Ocultar valores · Precios online de Dials (con la frase de qué se envía) · Spotlight.
3. Copia de seguridad: Guardar copia… (contraseña) · Restaurar copia… · Avanzado: carpeta de datos.

**Menú de barra:** Hoy: reloj (marcado) · recientes (máx. 5) · Otro reloj ▸ · separador · Abrir Bezel · Ajustes… · Salir.

**Ayuda:** cuatro tareas en una línea cada una, atajos, y al final "Estimaciones y privacidad" en tres líneas.
