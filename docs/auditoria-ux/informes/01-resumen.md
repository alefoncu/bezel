# Auditoría: pantalla Resumen

## Veredicto
El Resumen es un panel de bolsa, no un "qué tengo que hacer hoy". El propio código dice que responde "cuánto vale y si algo necesita atención", pero solo responde a lo primero: la atención queda al fondo. **Nota: 4,5/10.**

## Qué se ve primero y qué debería verse
**Hoy (1280x800):** cifra gigante, gráfico de 220 pt, cuatro métricas y la tarjeta de IA con su botón blanco. "Atención" empieza hacia el 88 % de la altura y se corta en la segunda fila. En la ventana mínima (`min-overview`) no aparece, ni tampoco "Ganancia/Pérdida".
**Debería:** 1) valor y una sola variación, 2) lo pendiente con su acción, 3) la evolución en pequeño, 4) qué llevo hoy.

## Problemas por gravedad

### Alta
1. **Lo urgente está enterrado.** `OverviewView.body` ordena header, gráfico, rejilla, IA, atención y galería. Solución: poner `attentionSection` justo bajo el valor.
2. **Avisos medio en inglés.** "Full service for Omega… is due dentro de 4 semanas." `AttentionService.items` construye las frases con `String` sin localizar (también "was due", "has no estimated market value", "No service history…", "was last updated"). Lo mismo con las notas de `notes(for:)` y la de otra divisa del gráfico. Los títulos "Full service" y "Water resistance test" vienen de `SampleData.swift`. Solución: `loc()` con formato y plurales, y datos de ejemplo en español.
3. **Dos ganancias distintas y un valor repetido.** Arriba "+1530 € · Último año", abajo "Ganancia/Pérdida +3200 €" sin periodo, y "78.300 €" dos veces. El usuario no sabe cuánto ha ganado. Solución: eliminar `summaryGrid` y escribir una línea: "+3200 € desde la compra". La variación del periodo va junto al gráfico.
4. **Lista de atención sin límite ni prioridad.** `ForEach(items)` pinta todo; con 30 relojes pueden ser decenas de filas, porque "sin valoración" y "sin historial" generan una por reloj. Vencido y próximo comparten naranja. Solución: máximo 3, vencidos en rojo, "Ver las N" hacia Mantenimiento, y agrupar la falta de datos en una fila ("4 relojes sin valorar").

### Media
5. **El aviso no lleva a resolverlo.** `AppRouter.reveal` abre Mis relojes con el inspector, sea un servicio, la marcha o una valoración. Solución: botón por tipo ("Programar", "Medir", "Valorar") que abra la hoja correspondiente.
6. **Frases largas.** El aviso del Hublot ocupa una línea de 1400 px con dos oraciones. Solución: dos niveles, "Hublot Classic Fusion" y "La marcha ha cambiado · Medir".
7. **Gráfico sobredimensionado.** 220 pt más selector y botón de expandir para una serie que varía un 2 % con eje recortado (76.000 a 79.000), lo que exagera el movimiento. Solución: 100-120 pt sin rejilla; clic para ampliar.
8. **Galería completa al final.** `collectionSection` repite "Mis relojes" entero, con huecos vacíos para los relojes sin foto, y su propio "Mostrar todo". Cada tarjeta lleva además hasta 6 datos (`WatchCard`). Solución: quitarla.
9. **Cabecera con 5 líneas de texto.** "Resumen" (barra), "Mi colección", saludo, cifra, variación y "Valor de mercado estimado". `DailyGreeting` rota frases decorativas ("La hora dorada pide…"). Solución: cifra, "Valor estimado" y variación; el reloj del día va en su bloque.

### Baja
10. Selector "1M 6M 1Y 5Y ALL" en inglés (`HistoryRange.rawValue`). Usar "1 M, 6 M, 1 A, 5 A, Todo".
11. Barra con cuatro menús de icono sin texto (+, check, varita, inspector). El check es "Llevar hoy" y no se entiende; en la ventana mínima la barra desborda. Solución: botón con texto "Hoy llevo…", varita fuera.
12. `DialBackdrop` de 340 pt tiñe media pantalla y resta contraste a "Último año". Reducirlo a la cabecera.
13. La tarjeta de IA muestra título y aviso casi en negro sobre fondo oscuro. **Probable artefacto de captura** (`glassEffect`); conviene comprobarlo en vivo.

No reporto el gráfico cortado en junio de `sec-overview-full` (parece la animación `chartReveal`).

## Qué quitar, fusionar o esconder
- **Eliminar:** tarjeta "Resumen de la colección" con IA (reescribe en prosa las cifras de encima, pide un clic y lleva descargo legal).
- **Eliminar:** galería del Resumen, métricas "Relojes" y "Valor estimado", saludos rotativos.
- **Fusionar:** "Capital invertido" y "Ganancia/Pérdida" en una línea bajo el valor.
- **Fusionar:** "Hoy en tu muñeca" y el menú check en un bloque "Hoy".
- **Esconder:** "Sorpréndeme" y "Comparar" en el menú de la app; selector de periodo y expandir dentro del gráfico ampliado.

## Pantalla propuesta (cabe sin scroll, también en ventana mínima)

```
78.300 €                               [Hoy llevo: TAG Aquaracer ▾]
Valor estimado · +3200 € desde la compra (+4,3 %)

PENDIENTE (3)
 ● Omega Speedmaster · Revisión en 4 semanas        [Programar]
 ● Rolex Datejust 41 · Hermeticidad en 2 meses      [Programar]
 ● Hublot Classic Fusion · La marcha ha cambiado    [Medir]

EVOLUCIÓN                          +1530 € último año
 [gráfico compacto, 110 pt, clic para ampliar]
```

Sin pendientes: una sola línea, "Todo al día".
