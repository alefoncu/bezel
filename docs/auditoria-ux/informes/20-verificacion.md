# 20 - Verificación adversarial
Contrastado con código y capturas, sin ejecutar la app. No he comprobado los recuentos de clics, el ancho con inspector ni las líneas estimadas.

## Confirmado
- Resumen: "Atención" va 5.ª; a 1280x800 asoman dos filas cortadas y en ventana mínima ninguna. 78.300 € repetido y dos ganancias (+1530 año, +3200 total).
- Ficha: 7 métricas, 8 pestañas, "Último uso" duplicado. Tabla de Mantenimiento sin "Hecho" (solo en pestaña Servicio).
- "Sorpréndeme" de la barra de menús registra el uso al instante.
- "Quitar foto" de la cabecera borra el archivo sin confirmar.
- Privacidad: Ayuda y Ajustes dicen que no se consulta ni envía nada; la app consulta Dials cada 15 min.
- Copia sin fotos ni documentos. PDF sin valor asegurado.
- Importación múltiple aplica un tipo a todos. El alta no abre el reloj creado. Chrono24 exige referencia.
- Filtro de documentos vacío dice "No hay documentos".
- Inglés: cadenas sin loc() o sin clave; Ayuda en inglés.
- Ocultar valores no tapa EventRow. Además, el evento de compra muestra el precio pagado (no lo dijo nadie).

## Falso, exagerado o artefacto
- Avisos de precio: la notificación solo salta desde DreamWatchSheet, pero "Atención" sí refleja el objetivo alcanzado.
- "Full service" como título es dato de ejemplo (la app localiza el título por defecto); la frase "for… is due" sí es un fallo real.
- Widgets en inglés o fusionarlos: no se compilan ni se incrustan. Irrelevante hoy.
- Artefactos: barra lateral blanca, texto negro de la tarjeta IA, hueco del gráfico de marcha.
- Solape de nombres en barras de uso: se ve en captura y parece real; verificar en vivo.
- "Abrir Bezel no reabre ventana": sin probar.

## Recortes que romperían algo
- Tipos de documento: NO borrar ni renombrar casos (SwiftData y copias dejarían de decodificar). Solo ocultarlos en el selector.
- "Estado al comprar", hora de uso, alerta de cambio, prioridad: quitar de la UI, conservar el campo (la copia lo exige). "Estado al comprar" no es duplicado exacto de "Estado".
- CSV: conservar "Resumen de la colección" (el importador lo relee) y no perder el valor asegurado. Traducir cabeceras exige ampliar los alias del importador.
- Copia con archivos: formato nuevo; debe seguir restaurando JSON antiguos.
- Quitar secciones: la preferencia guardada cae a Resumen sin fallo, pero hay que cambiar tests (count == 8, addMenuActions, Touch Bar).
- Touch Bar: también la usan las hojas (nativeDialogTouchBar) y tiene tests.
- Inspectores: el de mantenimiento es donde se ven los motivos de "Atención"; reubicarlos antes. Revisar acciones del de deseados.
- Pestaña Historial: también la usan los relojes deseados; dar "Ver todo" antes de quitarla.
- Chrono24: recién añadido (último commit). Esconder, no eliminar sin preguntar.

## Contradicciones y resolución propuesta
| Tema | Posturas | Propuesta |
|---|---|---|
| Detalle del reloj | 02: ficha en ventana, sin inspectores; 03: clic abre inspector; 07 se apoya en él | Ficha en la misma ventana; inspector fuera al final |
| Orden de Resumen | pendientes primero (02, 19) o valor primero (01, 16, 18) | Valor en una línea y justo debajo pendientes |
| Barra lateral | 3, 4 o 5 destinos | Hoy, Relojes, Cuidado; Informes a Archivo |
| Pestañas | 4 con nombres distintos | Resumen, Valor, Cuidado, Archivo |
| Tarjeta IA | eliminar (01, 14, 15) o esconder (16, 19) | Sacarla del Resumen; borrar código es decisión del dueño |
| Sorpréndeme | eliminar o esconder | Solo menú principal, con confirmación |
| Datos de medición | 06 elimina medias y tabla; 19 pide no recortar | Plegar, no eliminar |
| Estadísticas | a Resumen, a Informes o quitar | "Ver análisis" desde Hoy |

## Orden sugerido
1. Errores: idioma, privacidad, foto sin confirmar, Sorpréndeme, ocultar valores, tipo en importación.
2. Resumen y cabecera de ficha.
3. Mantenimiento como lista con "Hecho".
4. Navegación y pestañas.
5. Copia completa e informes.
