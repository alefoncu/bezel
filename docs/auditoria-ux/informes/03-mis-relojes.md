# Mis relojes: galería, lista, inspector y búsqueda

## Veredicto
**Nota: 5/10.** La galería es limpia y va por buen camino (foto, marca, modelo, valor). Falla en lo que pide el dueño: la pantalla no dice qué reloj necesita algo, el clic no abre nada, la barra tiene 7 controles y la lista muestra 9 columnas cortadas.

Capturas: `inspector-watch.png` no muestra el inspector (fondo y textos en blanco, artefacto), así que el inspector se juzga por `WatchInspectorView.swift`. Las fotos ausentes en `sec-myWatches.png` parecen artefacto (en `-full` salen).

## Qué se ve primero y qué debería verse
- **Hoy:** una fila de iconos sin etiqueta y, en cada tarjeta, foto y seis líneas de texto: marca, modelo, referencia (p. ej. `310.30.42.50.01.001`), valor, "+9,5 %  +3,7 s/día".
- **Debería:** 1) foto y nombre; 2) aviso solo si requiere algo (revisión vencida, desviación alta, puesto hoy); 3) valor; 4) el resto, en el inspector.

## Problemas por gravedad

### Alta
1. **Un clic no hace nada visible salvo resaltar** (`WatchGalleryView.swift`). El inspector arranca cerrado (`AppRouter.isInspectorPresented = false`) y la ficha exige doble clic. Solución: el primer clic abre el inspector; botón principal "Ver ficha" y doble clic como atajo.
2. **Ninguna señal de atención** (`WatchCard.swift`). Un recordatorio vencido o un reloj que adelanta 8,3 s/día se ven igual que uno sano. Solución: una sola insignia por tarjeta, la más urgente ("Revisión vencida", "+8 s/día"), y nada si está bien.
3. **Línea "-27,9 %  +8,3 s/día"**: dos magnitudes sin rótulo, mismo gris, parecen la misma cosa. Solución: quitar ambas de la tarjeta; la desviación solo como insignia cuando sea mala.
4. **Lista sobrecargada y cortada** (`WatchTableView.swift`, `sec-myWatches-list.png`). Nueve columnas visibles; "Último servicio" sale como "hace…/el añ…" y "Último uso" ni se ve. Referencia, Año y Precio de compra van antes que Valor. Solución: por defecto Reloj (con miniatura), Valor, +/- %, Estado, Último uso; el resto con `.defaultVisibility(.hidden)`.

### Media
5. **Barra con 7 controles**: +, check, varita, inspector, filtro, galería/lista, buscador. Tres menús son iconos crípticos y con ventana mínima aparece ">>" (`min-overview.png`, Resumen). Solución: +, filtro, vista, inspector y búsqueda; "Ponerme hoy" va al reloj (inspector y menú contextual); Sorpréndeme y Comparar, al menú Ver (Comparar además al seleccionar dos o más).
6. **Inspector: acciones al final y sin conclusión** (`WatchInspectorView.swift`). Hasta 12 filas antes de los botones; "Detalles" (año, movimiento, caja, papeles) va antes que el valor; "Última medición" y "Salud de medición" dicen casi lo mismo. Solución abajo.
7. **Búsqueda** (`SearchResultsView.swift`, `search.png`): resultados sin foto y con un icono de reloj genérico; no dice por qué coincide (busca en serie, apodo y notas pero solo enseña la referencia); un resultado de servicio o documento abre el reloj, no el registro (`open(hit.watch)`); queda un inspector "Sin selección" ocupando un cuarto de pantalla. Solución: miniatura, campo coincidente, abrir el registro, ocultar inspector al buscar y Return abre el primero.
8. **Selección múltiple imposible en galería**: `onTapGesture` reemplaza siempre la selección; "Comparar" y las acciones múltiples solo funcionan en lista. Además arriba/abajo mueven de uno en uno, no por filas.
9. **No se puede ordenar la galería** (siempre marca y modelo) y el subtítulo "7 relojes" no da el total. Solución: orden dentro del menú de filtro (Marca, Valor, Atención, Sin usar) y "7 relojes · 78.300 €" respetando el ocultar valores.

### Baja
10. Menú contextual de 10 entradas, con "Eliminar…" pegado a "Archivar". Dejar: Ver ficha, Ponerme hoy, Editar, Añadir ▸ (medición, servicio, valoración), separador, Archivar, separador, Eliminar.
11. `lineLimit(2, reservesSpace: true)` en el modelo deja un hueco antes de la referencia en casi todas las tarjetas.
12. Sin foto, un gran cuadro gris con icono. Poner "Añadir foto".

## Quitar, fusionar, esconder
- **Eliminar:** referencia, % y s/día de la tarjeta; "Sorpréndeme" de la barra (candidata a desaparecer de la app); "Mostrar inspector" del menú contextual si el clic ya lo abre.
- **Fusionar:** "Última medición" + "Salud de medición" en una fila; Caja + Papeles en "Completo: caja y papeles"; menús check y varita fuera de la barra.
- **Esconder:** Año, Referencia, Precio de compra, Precisión y Último servicio como columnas opcionales; movimiento, año y precio de compra bajo "Más" en el inspector.

## Propuesta de pantalla ordenada

```
Mis relojes · 7 · 78.300 €            [+] [En colección · Orden ▾] [▦ ☰] [◨] [Buscar]

[ foto ]          [ foto ]          [ foto ]
! Revisar         Puesto hoy
Hublot            TAG Heuer         Rolex
Classic Fusion    Aquaracer         Datejust 41
4900 €            2450 €            9800 €
```

Inspector:
```
[foto]
Hublot Classic Fusion
Adelanta 8,3 s/día · conviene revisar      <- conclusión
4900 €   -27,9 % desde la compra
[ Ver ficha ]   [ Ponerme hoy ]   [ ··· Medir, Editar ]
Próximo: revisión, en 2 meses
Último uso: hace 3 días
Más ▸ referencia, año, movimiento, caja, papeles, compra
```
