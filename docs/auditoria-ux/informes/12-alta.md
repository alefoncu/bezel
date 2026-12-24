# 12 - Alta, edición, catálogo e importación Chrono24

**Nota: 5/10.** La base es buena (solo marca y modelo obligatorios, bloques plegados). Falla en el orden: el atajo real (catálogo) es un botón pequeño, faltan foto y valor, al guardar no se ve el resultado y Chrono24 está escondido y es un trámite.

## Pasos hasta tener un reloj guardado (deducido del código y capturas, no ejecutado)
| Vía | Clics | Además |
|---|---|---|
| Manual | "+" > Añadir reloj > (clic en Marca si no hay autofoco) > Añadir = 3-4 (o Cmd-N) | escribir marca y modelo |
| Catálogo | "+" > Añadir reloj > Buscar en el catálogo > resultado > Añadir = 5, con dos hojas apiladas | escribir referencia |
| Chrono24 | Safari: Guardar como + Archivo web + Guardar; Bezel: menú Archivo > Importar > Elegir archivo > elegir > Importar = unos 9-11 | dos apps |
| Ver lo creado (manual/catálogo) | +2: ir a Mis relojes y abrirlo | |

Objetivo: catálogo en 2 clics ("+", resultado > Añadir con Intro) y ficha abierta sola.

## Se ve primero / debería verse
Hoy: título, "Básico", un botón gris de catálogo, cuatro campos y cuatro cajones ("Propiedad, Conjunto, Técnico, Opcional").
Debería: un buscador grande con foco; debajo "o escribirlo a mano"; tras elegir, foto y nombre confirmados, y precio pagado.

## Problemas por gravedad
### Alta
1. **Al añadir no se abre el reloj.** `AddWatchSheet` (WatchFormView.swift) descarta el `Watch` que devuelve `WatchEditor.create`. Chrono24 sí hace `router.reveal`. Solución: la misma llamada.
2. **Catálogo como accesorio.** `CatalogWatchPicker` es un botón que abre una segunda hoja (560x460); solo existe si el proveedor es "dials". Solución: campo de búsqueda en la propia hoja, resultados en línea, con foco.
3. **Chrono24 invisible.** Solo en el menú Archivo (AppCommands.swift); no está en "+" ni en el estado vacío (`NoWatchesView`, cuyo "Traer tus datos" lleva a Informes). Solución: "Añadir > Desde Chrono24" y aceptar arrastrar el .webarchive a la ventana. Instrucción en 3 pasos numerados, no un párrafo gris.
### Media
4. **Jerarquía de campos.** El precio pagado está plegado en "Propiedad"; valor de mercado y nº de serie, en "Opcional", último cajón. No hay foto en el formulario. "Opcional" es un cajón de sastre (todo salvo marca y modelo es opcional).
5. **Editar abre mal.** Propiedad y Opcional desplegados, pero Conjunto y Técnico quedan en medio y Opcional fuera de vista (sheet-edit). Se ven datos secundarios (Comprado a, Lugar) antes que el valor.
6. **Texto en inglés:** "Condition at Purchase" sin traducción en Localizable.xcstrings (visible en sheet-edit). No es artefacto.
7. **Chrono24 exige referencia** (`Importar` desactivado sin decir por qué, Chrono24ImportView.swift), mientras el alta manual no la exige y el parser admite referencia vacía. Solución: exigir solo marca y modelo.
### Baja
8. Dos "estados" casi iguales: "Condition at Purchase" (Propiedad) y "Estado" (Opcional).
9. "Tipo de movimiento" nace en Automático (WatchDraft): dato inventado si es cuarzo o manual. Usar "Sin especificar".
10. Fecha de compra = interruptor + selector (dos filas). Un campo "Comprado el" con "Añadir fecha".
11. Los errores de validación (año, importes) salen en alerta al pulsar Añadir; mostrarlos bajo el campo. "Moneda" va en Propiedad pero el valor y el seguro, en Opcional.
12. Hojas sobredimensionadas: medio vacías en Nuevo y Chrono24 (artefacto posible en la altura de captura).

## Quitar / fusionar / esconder
- **Eliminar:** "Condition at Purchase" (basta Estado); "Comprado a" + "Lugar de compra" fusionados en uno; "Etiquetas colgantes" y "Manuales" como campos propios (van a "Accesorios").
- **Fusionar:** "Conjunto" (6 selectores + texto) en casillas Caja / Papeles / Garantía y un texto "Otros"; "Nuevo reloj" y "Nuevo reloj soñado" (`DreamWatchSheet`) en una hoja con selector "Lo tengo / Lo quiero".
- **Esconder:** Técnico entero (rellenable desde la ficha, pestaña Detalles); valor de seguro a la pestaña Valor o Documentos.
- **Chrono24:** valorar descartarlo si el catálogo cubre los casos: depende de raspar HTML de Safari (frágil ante cambios de la web) y solo lee euros. Como mínimo, mantenerlo como opción secundaria.

## Propuesta de hoja
```
Nuevo reloj                      [Lo tengo | Lo quiero]
[ Buscar por referencia o modelo...            ]  (foco)
  foto  Speedmaster Professional · Omega · 310.30...
  No está en el catálogo? Escribirlo a mano  ·  Importar de Chrono24
--- tras elegir ---
[foto]  Marca / Modelo / Referencia
Precio pagado [     EUR]     Comprado el [  ]
> Más detalles (año, estado, caja y papeles, serie, notas)
                                  Cancelar   [Añadir]
```
Edición: orden Identidad, Compra y valor, Conjunto, Notas, Técnico; solo los dos primeros abiertos.
