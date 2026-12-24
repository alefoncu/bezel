# 17 · Textos: microcopy, idiomas, jerga y relleno

**Veredicto.** El catálogo tiene las 846 claves traducidas, pero muchas frases se montan como `String` y no pasan por él: la app habla spanglish justo en lo importante (avisos, ficha, gráficos). Además sobra texto defensivo y parte de él es falso.
**Nota: 4/10.**

**Se ve primero** (Resumen): cifra, gráfico, cuatro métricas que la repiten, tarjeta de IA con descargo y, abajo, "Atención" en medio inglés.
**Debería verse primero:** la cifra y "Atención" con frases de 4-6 palabras.

## Problemas

### Alta
1. **Textos que se contradicen sobre la privacidad.** `HelpView.swift:27,36` dice "no consulta precios en internet" y "nada se envía a ningún servidor"; `SettingsView` (Mercado, Privacidad) dice que consulta Dials al abrir y cada 15 minutos, enviando referencias y moneda. Avisos (`SettingsView:104` y clave "No market-data service…") afirma que no hay servicio de datos. Solución: una sola frase verdadera ("Tus datos se quedan en este Mac. Para fotos y precios, Bezel envía a Dials solo la referencia y la moneda.") y borrar las demás.
2. **Inglés visible**, por saltarse `loc()`:
   - `AttentionService.swift:43,59`, `MaintenanceOverview.swift:55-56`: "Full service for Omega… is due dentro de 4 semanas".
   - `ReminderService.swift:199` (notificación), `PriceAlertService.swift:40,48` (avisos).
   - `WatchWearSection.swift:37,39`: "Days Worn This Year", "7 of 90 days".
   - `InsightsView.swift:113,227`: "57 days".
   - `WatchValueTab.swift:43,62,67,190`, `WatchDetailsTab.swift:31`: "Purchase Date", "As of", "Show All 37".
   - `WatchTimeline.swift:72,83`: "Estimated value 6900 €", "5 measurements".
   - `WatchServiceTab.swift:113,171`: "Due 22 ene 2027".
   - `QuickActionsSheet.swift:31,40`: "Open Resumen".
   - `DocumentsView.swift:20`: "4 documents". `DreamWatchMetrics.swift:53`: "above target".
   - `SettingsView.swift:93` ("days before"), `WatchTimingPanel.swift:126`, `TimingSessionDetailView.swift:53`, `DocumentBrowser.swift:60`.
   - `ReportBuilder.swift:73,159`: cabeceras CSV en inglés, mientras Importar anuncia "Marca, Modelo…".
   - Rangos `1M/1Y/5Y/ALL`, `7D/30D` (`ValueHistory.swift:4`, `WatchTimingSummary.swift:4`): usar "1 M · 1 A · 5 A · Todo".
   Solución: claves con plurales en el catálogo y un test que falle si aparece inglés.
   (No cuento como fallo los nombres de documentos ni "Sample Watchmaker": son datos de ejemplo. El título "Full service" del recordatorio también; la frase "is due" sí es código.)

### Media
3. **Un concepto, varios nombres.** "Valor de mercado estimado / Valor estimado / Valor de la colección" → "Valor". "Usar hoy / Llevarlo hoy / puesto" → "Me lo pongo hoy". "Ganancia/Pérdida (latente)" → "Ganancia". "Resumen" nombra sección, pestaña, tarjeta IA e informe. Grupo "Análisis" contiene "Estadísticas". "Colección deseada/reloj deseado" suena raro → "Deseados".
4. **Jerga.** "Marcha +3,7 s/día · ± 0,1 · confianza Alta" → "Adelanta 3,7 s al día"; margen y confianza en un tooltip. "Conjunto" → "Caja y papeles". "Latente" fuera. "SYNC" → "Ahora". "Estado" y "Estado de medición" juntos en Mantenimiento confunden → "Precisión". La hoja Chrono24 manda abrir "Watch Collection" sin explicar qué es.
5. **Gramática:** "1 requieren atención, 2 próximos" (Mantenimiento). Falta plural.
6. **Párrafos que nadie leerá.** Reescrituras:
   - Medición (`TimingSyncSheet`): tres textos → "Pulsa cuando el segundero marque 12." El resto, a Ayuda.
   - Aviso de Atención: "La marcha ha cambiado de forma notable… Plantéate revisar…" → "Hublot: adelanta el doble. Revísalo."
   - Valor: tres notas al pie ("Lo que pagaste…", "son estimaciones…", "No es un valor de mercado") → ninguna.
   - Informes: intro y 10 descripciones de 2-3 líneas → solo título; descripción en tooltip.
   - Recordatorio: "Sugerencia: cada 12 meses."
   - Valoración: borrar el pie "Se guarda como una estimación…".
   - Tarjeta IA: "no es asesoramiento financiero", solo tras generar.
   - "Haz doble clic en una sesión…": sobra.
   - "Datos de ejemplo (no es un valor real)" en cada fila del historial: una etiqueta única.

## Quitar / fusionar / esconder
- **Eliminar:** pies de Valor, descargos repetidos (queda uno en Ayuda), columna "Origen" repetida.
- **Fusionar:** textos de privacidad en uno; "Días de uso / Último uso / 90 días / Proporción" en "24 días este año · último hace 2 semanas".
- **Esconder:** margen ±, confianza, origen del precio y explicaciones del método tras un (i).

## Pantalla propuesta (Resumen)
1. **78.300 €** · +1.530 € este año
2. **Por hacer (3)**
   - Speedmaster: revisión en 4 semanas
   - Datejust: prueba de agua en febrero
   - Hublot: adelanta el doble
3. Gráfico (1 M · 1 A · Todo)
4. Relojes

Sin tarjeta IA ni fila de métricas repetidas.

**Regla de estilo:** título ≤3 palabras, aviso ≤8, ayuda ≤1 frase; lo demás, a Ayuda.
