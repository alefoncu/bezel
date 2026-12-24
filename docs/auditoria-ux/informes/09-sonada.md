# 09. Colección deseada (soñada)

**Nota: 5/10.** La rejilla es limpia y la foto manda, pero la sección no contesta deprisa a la única pregunta que importa: ¿puedo comprarlo ya y cuánto falta? Además, los avisos, que son su razón de ser, no saltan en el flujo principal.

Evidencia: capturas `sec-dreamCollection*`, `inspector-dream`, `sheet-adddream` y código. El inspector sale en negro (artefacto); lo describo desde `DreamInspectorView.swift`. Las fotos grises de la captura 1280x800 parecen carga asíncrona (en `-full` salen): no lo reporto.

## Qué se ve primero y qué debería verse
- **Hoy:** foto enorme, marca, modelo, referencia, precio estimado, cambio desde que se añadió, gráfica azul, objetivo y, al final, en gris, la distancia al objetivo (y en inglés).
- **Debería:** foto, modelo, **"Faltan 1.900 €"** (o "Ya está a tu precio" en verde) y debajo "Ahora 21.400 € · Objetivo 19.500 €".

## Problemas
### Alta
1. **Los avisos no saltan al registrar una valoración.** `PriceAlertService.evaluate` solo se llama en `DreamWatchSheet.save()`. `RecordValuationSheet.save()` (menú contextual e inspector) llama a `recordManual` y nada más; el refresco automático de `RootView` (cada 15 min, incluye deseados) tampoco evalúa. Ajustes y el formulario prometen lo contrario. **Solución:** evaluar los avisos en un único punto de `MarketValueService` (manual y `apply`).
2. **Texto en inglés dentro de una app en español:** "1900 € above target (8,9 %)" (`DreamTargetStatus.summary`), "Target reached: … below it", "at target / ±5% change" (`DreamInspectorView.alertSummary`), avisos de `PriceAlertService` y de `AttentionService` ("has reached your target price"). **Solución:** localizar con formato.
3. **Jerarquía invertida en la tarjeta** (`DreamCard.targetRow`): lo decisivo va último y repartido en dos líneas. Conviven dos porcentajes de base distinta (-9,1 % y 8,9 %) que parecen contradecirse. **Solución:** una línea grande "Faltan X €", sin porcentaje.

### Media
4. **Formulario de alta largo** (`sheet-adddream`): 4 secciones, unos 12 controles; los avisos quedan cortados bajo el pliegue y vienen apagados, así que quien pone objetivo no recibe aviso. **Solución:** ver propuesta.
5. **Mensajes contradictorios sobre el mercado:** el formulario dice "Bezel actualiza el precio anunciado cuando hay datos de mercado"; Ajustes dice que no hay ningún servicio conectado, pero `AppEnvironment` usa `DialsMarketDataProvider`. **Solución:** una sola frase veraz, o ninguna.
6. **Gráfica que no informa:** `Sparkline` sin ejes, sin periodo (un año, no dicho) y sin línea de objetivo; ocupa más que la distancia. Cambio "desde que se añadió" y gráfica de un año miden periodos distintos. **Solución:** quitarla de la tarjeta.

### Baja
- El inspector repite la tarjeta y suma unas 9 filas; las acciones quedan al final.
- "Mover a Mis relojes" (el momento feliz) solo está en menú contextual, inspector y detalle. Con objetivo alcanzado debería ser un botón en la tarjeta.
- El selector muestra "Prioridad" sin "Ordenar por". El buscador dice "Buscar en la colección" estando en deseados.
- La ficha de un deseado tiene 5 pestañas (`WatchDetailView:77`) y 5 métricas de cabecera.

## Quitar, fusionar, esconder
- **Eliminar:** sparkline de la tarjeta; "Avisar ante un cambio importante" y su stepper; porcentaje de distancia; orden por marca.
- **Fusionar:** "Valor al añadirlo" y "Cambio desde que se añadió" en una línea; objetivo, valor y distancia en un bloque; ficha de deseado en 2 pestañas (Resumen y Precio; fotos y detalles dentro de Resumen).
- **Esconder:** referencia, año, moneda, prioridad y notas en "Más opciones"; cambio histórico solo en inspector o ficha.
- **A valorar:** fusionar la sección con Mis relojes como segmento "Tengo / Deseo". Con 2 o 3 relojes no justifica entrada propia. Decisión de navegación a coordinar con ese informe.

## Propuesta de pantalla
1. Barra: "Deseados · 2", botón "Añadir", orden fijo por cercanía al objetivo (sin selector con pocos relojes).
2. Si alguno está a precio: va primero, borde verde, "Ya está a tu precio" y botón "Lo he comprado".
3. Tarjeta: foto; marca y modelo; **"Faltan 1.900 €"**; "Ahora 21.400 € · Objetivo 19.500 €"; antigüedad de la estimación solo si es vieja, con botón "Actualizar precio".
4. Inspector: distancia, "Actualizar precio", "Lo he comprado", y después el detalle.
5. Alta: buscar en catálogo (rellena marca, modelo, referencia), **Precio objetivo**, Precio actual, Añadir. Aviso activado por defecto al haber objetivo. El resto en "Más opciones".
