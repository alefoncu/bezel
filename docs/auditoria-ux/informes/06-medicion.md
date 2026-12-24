# Medición (cronometría): auditoría

## Veredicto
El gran "+8,3 s/día" funciona, pero debajo hay un informe de laboratorio: cinco frases, gráfico, tres medias, dos tablas y un análisis por posición. Lo que el usuario quiere saber ("¿va bien?, ¿qué hago ahora?") queda repartido y repetido.

**Nota: 4,5 / 10**

## Qué se ve primero y qué debería verse
- Hoy (sec-timing): marca, modelo, referencia, cifra, "± 0,1 · confianza Alta", "Atención", 4 viñetas y una frase naranja. El botón queda suelto arriba a la derecha.
- Debería: **veredicto en palabras + cifra + un motivo + un botón**. Ejemplo: "Atención: se ha acelerado. +8,3 s/día (antes +3,8). [Medir ahora]".

## Problemas por gravedad

### Alta
1. **La misma cifra hasta 7 veces** (watch-timing-full): cabecera "Última medición", "Marcha actual", viñeta "Última medición: +3,7", media 30 d, media 90 d, tabla de sesiones y tabla de mediciones. "Excelente" sale 2 veces. Solución: en la pestaña, quitar del encabezado de ficha "Última medición" y "Estado" (o no repetirlos abajo); quitar viñeta con cifra y medias.
2. **Diagnóstico mal ordenado** (WatchHealthService.assess + HealthReasonsView): el único motivo de "Atención" es la 3.ª de 4 viñetas; la 1.ª dice "dentro de ±15" bajo un titular de alarma. Después, otra frase naranja (WatchTimingPanel.header) repite lo mismo. Solución: mostrar solo el primer `concern`, fusionado con la frase de tendencia; con todo bien, ninguna viñeta. "Último servicio hace..." no pertenece aquí.
3. **Sesión en curso enterrada** (WatchTimingPanel.body): `activeSessionCard` va tras cabecera, gráfico y medias; bajo el pliegue. Además duplica "Añadir medición". Solución: si hay sesión activa, sustituye a la cabecera como primer bloque: "Midiendo · 1 medición · vuelve a medir mañana [Añadir medición]".
4. **Sección "Medición" = pestaña de la ficha** (TimingView): muestra un reloj elegido por orden de marca (primero con sesiones), sin foto, con el selector escondido en la barra. No responde "¿cuál tengo que medir?". Solución: la sección es una lista de relojes (foto, marcha, estado, última medición, botón Medir), ordenada por atención; al abrir uno, el detalle.
5. **Textos en inglés**: `offsetDescription` (TimingSyncSheet) devuelve String sin `loc` ("The watch is 1,20 s ahead/behind"), justo el resultado de medir; no está en xcstrings. En `activeSessionCard`, "measurement(s)" va interpolado como String. El selector muestra 7D/30D/3M/1Y/ALL (TimingRange.rawValue).

### Media
6. **Dos tablas** con 6 columnas. En Sesiones, Estado, Mediciones, Duración y Confianza son idénticas en las 5 filas; solo cambian fecha y marcha. "Historial de mediciones" (hasta 200 filas, "Desviación") duplica TimingSessionDetailView. Detalle oculto tras doble clic, explicado con un pie de texto.
7. **Guardar medición pide trámite** (sheet-timing, `captured`): formulario con Posición, Uso y Nota antes de guardar. Solución: botón Guardar destacado y "Añadir detalles" plegado (Posición visible solo como chips; "Uso" fuera).
8. **Final sin siguiente paso** (`saved`): "toma otra medición más tarde", sin cuándo. Solución: "Vuelve mañana a esta hora [Recordármelo]".
9. **Hoja SYNC con demasiada letra**: tres bloques de texto; el aviso del cuarto de segundo sale en cada medición. El reloj de 44 pt con centésimas compite con la instrucción. Solución: "Pulsa cuando el segundero marque 12" + botón; aviso solo la primera vez.
10. **Gráfico sin referencia de "bueno"**: falta banda ±6 s/día; con sesiones cada 2 meses, 7D/30D quedan vacíos. El botón de ampliar pisa la serie. (El gráfico en blanco o diminuto de sec-timing* parece artefacto de la animación `chartReveal`; en watch-timing se pinta.)
11. **Estado con una sola medición** (por código, no capturado): "—", gráfico vacío, tres "Sin datos", tabla y texto de posiciones. Solución: solo tarjeta "Falta la segunda medición".

### Baja
12. "± 0,1 s/día · confianza Alta": jerga; convive con "el pulso humano tiene un cuarto de segundo". Esconder en ayuda emergente; mostrar solo si la confianza es baja.
13. Tablas con fila vacía sobrante (altura fija calculada).

## Quitar / fusionar / esconder
| Función | Acción |
|---|---|
| Medias 30/90/365 días | Eliminar (la tendencia ya lo dice) |
| Historial de mediciones | Eliminar (vive en el detalle de sesión) |
| Viñetas + frase de tendencia | Fusionar en una frase |
| Tabla de sesiones | Esconder en "Ver historial" (fecha y marcha; confianza solo si no es Alta) |
| Análisis por posición y posición nocturna | Esconder en "Avanzado"; fuera, una línea: "De noche, déjalo corona arriba" |
| Selector de rango | Reducir a 1A / Todo, o quitar |

## Propuesta de pantalla (1280x800 sin scroll)
1. Cabecera compacta: foto pequeña, modelo, selector junto al nombre.
2. **Estado**: "Va bien" / "Atención", cifra grande "+8,3 s/día", una frase ("se ha acelerado: antes +3,8").
3. **Acción**: un único botón prominente (Medir / Añadir medición) pegado a la cifra, con el estado de la sesión debajo.
4. **Gráfico** con banda ±6.
5. Plegados: "Historial (5 sesiones)" y "Por posición".
