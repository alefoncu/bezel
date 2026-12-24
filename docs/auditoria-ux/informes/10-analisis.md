# Auditoría: pantalla Análisis (InsightsView.swift)

**Nota: 4/10.** Es un volcado de estadísticas con seis bloques y unas 2,5 pantallas. Cuatro de las cinco cifras de arriba ya están en Resumen, y lo que sí ayuda a decidir queda enterrado o fuera del primer vistazo.

## Qué se ve primero y qué debería verse
- **Hoy (1280x800):** Relojes, Valor, Invertido, Ganancia, Media; tres "récords"; el gráfico de uso. Coste por uso queda cortado; precisión, mantenimiento y composición no se ven.
- **Debería:** 1) qué reloj no me pongo y cuánto me cuesta; 2) cuáles han ganado o perdido valor. Totales y próximo servicio ya los da Resumen.

## Qué sirve para decidir
| Dato | ¿Decide algo? | Acción |
|---|---|---|
| Relojes, Valor, Invertido, Ganancia | Sí, pero repetido de Resumen | Eliminar aquí |
| Valor medio por reloj | No | Eliminar |
| Más valioso | No, ya se sabe | Eliminar |
| Mayor revalorización / depreciación | Sí (vender o conservar), pero solo extremos | Fundir en lista completa |
| Días de uso (251) | No | Eliminar |
| Más usado / Menos usado | Repite la 1ª y última barra | Eliminar |
| Barras de uso | Sí (rotar, vender) | Conservar |
| Coste por uso | Sí | Fundir en la misma fila del uso |
| Más preciso / Más estable | Curiosidad | Mover a Medición |
| Próximo servicio | Sí, pero es de Resumen/Mantenimiento | Eliminar |
| Por marca | Marginal (concentración) | Plegar |
| Por movimiento | No | Eliminar |
| Adquisiciones por año | No, es historia | Informes |

## Problemas por gravedad

### Alta
1. **Duplica Resumen** (`collectionSection`). Además, con otros nombres ("Valor de la colección" / "Valor estimado") y con dos ganancias distintas sin explicar: Resumen destaca +1530 € (último año) y aquí +3200 € (latente). Solución: borrar la sección.
2. **Uso repartido en tres representaciones** (fichas, barras, tabla de coste) con los mismos 7 nombres dos veces. La tabla se ordena por días, no por coste (249, 208, 202, 81, 262, 940, 567): no se puede leer. Solución: una tabla única Reloj · barra de días · €/uso, con los menos usados arriba.
3. **El selector de periodo engaña** (`costPerWear`, `WearStatistics.overview`): el coste por uso se calcula siempre con todo el historial, pero está bajo "Este año". Solución: rotularlo "€/uso (total)".
4. **Gráfico de uso ilegible** (`BarChartView.swift`): nombres dentro del área de dibujo, cruzados por líneas y pegados a la barra del reloj anterior; no se sabe qué barra es de quién. Es geometría, no material, así que no parece artefacto de captura (verificar en la app). Solución: filas propias (nombre a la izquierda en columna fija, barra, cifra), sin rejilla.

### Media
5. **Textos en inglés** codificados: "57 days", "12 days", "watch/watches" y las notas finales de `caveats`. Solución: localizar con plurales.
6. **Récords sin valor**: "Más estable ± x s" es desviación que nadie interpreta; "Próximo servicio" toma la fecha mínima aunque esté vencida y la sigue llamando "Próximo". Solución: sacar ambos de aquí.
7. **Composición**: tres gráficos al final. "Adquisiciones" incluye relojes vendidos (`!= .dream`) mientras el resto solo los que se poseen, y cuenta todos pero solo suma el gasto en la moneda preferida. "Por movimiento" no cambia ninguna decisión.
8. **Ruido textual**: cada sección lleva título más pregunta ("Colección / ¿Qué tengo y cuánto vale?"). Quitar las preguntas y las dos explicaciones en gris (pasar a `.help`).

### Baja
9. "Vacheron Constantin Overseas" sale centrado en dos líneas y desalineado (`tile`, botón `.link`). Usar alineación a la izquierda.
10. El selector flota solo a la derecha, lejos de la cabecera "Uso". Ponerlo en la misma línea del título.

## Recortes
- **Eliminar:** sección Colección, Valor medio, Más valioso, Días de uso, fichas Más/Menos usado, Por movimiento, Próximo servicio.
- **Fusionar:** barras + coste por uso; revalorización + depreciación en lista por reloj.
- **Mover/esconder:** precisión a Medición; adquisiciones a Informes; marca en un desplegable cerrado.
- **Opción a valorar:** eliminar "Análisis" de la barra lateral y llevar las dos tablas a Resumen (desplegable) o como columnas ordenables en Mis relojes. Sin lo duplicado, apenas justifica sección propia.

## Propuesta de pantalla (cabe en 1280x800)
```
Análisis
1. Titular: "Hublot: 12 días puesto este año · 567 € por uso"   (clic abre la ficha)

2. Uso                                   [Este año | 12 meses | Todo]
   Hublot Classic Fusion    ▌          12 días    567 €/uso
   Vacheron Overseas        ██         24 días    940 €/uso
   ...                                 (menos usados primero; columnas ordenables)

3. Valor (desde la compra)
   Rolex GMT-Master II          +25,4 %   +x €
   ...
   Hublot Classic Fusion        -27,9 %   -x €

4. > Reparto por marca   (plegado)
```
