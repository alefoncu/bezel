# Crítica de interfaz 03: el usuario nuevo

**Perfil:** tengo 2 o 3 relojes, no sé qué es la «marcha», instalo Bezel hoy.

**Método:** capturas (`before/small`, incluidas `empty-*`, y `before-min/small`) y lectura del código de `Bezel/`. No he lanzado la app. Lo marcado **[código]** está deducido del código y conviene comprobarlo en marcha.

## Veredicto

La app es bonita, las fotos de los relojes lucen y «Hoy» se entiende en cinco segundos cuando ya hay datos. Pero está diseñada para quien ya sabe de relojes y ya la ha llenado. A un novato le fallan cuatro cosas: el primer día no le guía, habla en jerga, esconde acciones importantes (vender, borrar, informe del seguro) y no le dice qué hacer después de cada paso.

## Las 10 prioridades

| # | Problema | Gravedad |
|---|----------|----------|
| 1 | «Cambiar» el reloj de hoy **añade** otro en vez de sustituirlo, y la portada puede no cambiar **[código]** | Fallo |
| 2 | Vender no tiene botón, no pide confirmación ni precio ni fecha | Fallo de flujo |
| 3 | La medición no dice «el segundero **de tu reloj**» y hay otro segundero dibujado justo encima | Bloqueante |
| 4 | El informe del seguro solo está en Archivo › Exportar, y sale «Valor asegurado 0 €» si no rellenaste un campo escondido **[código]** | Grave |
| 5 | «Marcha», «s/día», «+/−», «SYNC», «confianza», «lectura», «sesión»: nada se explica en su sitio | Grave |
| 6 | «Prueba un ejemplo» crea un reloj casi vacío que se mezcla con los tuyos | Grave |
| 7 | El precio pagado y el valor asegurado están plegados al añadir un reloj | Grave |
| 8 | «4 cosas por hacer» en Hoy, «2 cosas para hacer ahora» en Cuidado y un «2» en la barra lateral | Confuso |
| 9 | «Atención» con un texto que dice que está dentro de margen | Confuso |
| 10 | «Colección deseada», «Deseados», «Deseado» y «Vendido» (que incluye archivados) | Incoherencia |

---

## 1. Primer arranque

**Me gusta**
- «Tu colección empieza aquí», el reloj dibujado y tres tarjetas. Es la pantalla más clara de la app.
- «Añadir un reloj» destaca sobre las otras dos.

**No entiendo**
- «Importa un CSV o una copia»: no sé qué es un CSV, y «una copia» ¿de qué?
- «Explora con un reloj de ejemplo»: ¿se mezcla con los míos? ¿cómo lo quito?
- La barra lateral ya ofrece seis secciones vacías, más «Ajustes». No sé por dónde empezar.
- No se dice que todo se queda en mi Mac, que es lo que me daría confianza para meter números de serie y facturas.

**Dónde abandonaría**
- Si pulso el ejemplo: aparece «Ejemplo · Reloj de campo», sin foto, sin uso, sin mediciones ni servicios. No enseña nada de la app. Cuenta 1.350 € en mi colección y, al tener referencia (`SAMPLE-001`), entra en la consulta automática de precios **[código]**. Dice «Bórralo cuando quieras», pero la ficha no tiene botón de borrar.

**Propuesta**
- Subtítulo: «Guarda tus relojes, sus papeles y su valor. Todo se queda en este Mac.»
- Tarjetas: «Añadir mi primer reloj · Busca el modelo o escríbelo», «Ya tengo una lista · Desde Excel, Numbers o una copia de Bezel», «Ver cómo queda · Colección de muestra».
- El ejemplo debe ser una colección de demostración completa (2 o 3 relojes con foto, usos, una medición y una factura), aislada, con una franja fija «Estás viendo datos de muestra · Salir y empezar la mía».
- Después del primer reloj, una lista corta en «Hoy»: ① añade una foto ② di cuál llevas ③ guarda la factura ④ haz una copia de seguridad.

## 2. Añadir un reloj

**Me gusta**
- Solo marca y modelo son obligatorios.
- El buscador de catálogo rellena marca, modelo y referencia con miniatura. Es lo mejor del formulario.
- Las secciones plegadas no abruman.

**No entiendo**
- «Referencia o modelo»: no sé qué es la referencia ni dónde mirarla.
- El buscador parece un campo más, con el texto alineado a la derecha. No invita a empezar por él.
- «Propiedad», «Conjunto», «Técnico», «Opcional»: ¿«Conjunto» de qué? ¿«Opcional» guarda el valor del reloj y el número de serie, que son lo que más importa para el seguro?
- «Añadir» está gris y no dice por qué.
- No puedo poner mi foto aquí.

**Dónde abandonaría**
- No abandonaría, pero guardaría solo marca y modelo. Después «Hoy» enseña una colección sin valor y sin ganancia, y no sé por qué.

**Propuesta**
- Paso 1: un buscador grande, «¿Qué reloj es? Escribe marca o modelo», y debajo «No lo encuentro, escribirlo a mano».
- Paso 2: «Tu reloj» con foto (arrastrar, elegir o usar la cámara del iPhone), «¿Cuánto pagaste?», «¿Cuándo?», «Número de serie (para el seguro)».
- Ayuda bajo Referencia: «Número de modelo. Suele venir en la garantía o en la caja».
- Renombrar: «Propiedad» → «Compra», «Conjunto» → «Caja y papeles», «Opcional» → «Valor, seguro y número de serie».
- Al terminar: «Guardado. ¿Lo llevas hoy? · Añadir factura · Añadir otro».

## 3. Registrar el uso

**Me gusta**
- «Usar hoy» de un clic, y «Con el día basta».
- «¿Qué llevas puesto?» con miniaturas cuando no has marcado nada. Excelente.
- El icono en la barra de menús.

**No entiendo**
- «Usar hoy» suena a «utilizar». Al pulsarlo otra vez se desmarca y no lo parece.
- «Cambiar» abre una lista de casillas. Si llevo el TAG y elijo el Vacheron, quedan marcados los dos y la portada sigue mostrando el TAG (se enseña el primero por orden alfabético), con «y 1 reloj más» **[código, `OverviewView.wristHero` y `wearMenu`]**. Creeré que no funciona.
- «Usar hoy», «Registrar uso», «Registrar otro día…»: tres nombres para lo mismo.
- El cuadriculado de «Estadísticas» no tiene leyenda ni meses.

**Propuesta**
- «Lo llevo hoy» → «✓ Lo llevas hoy» (con «Deshacer»).
- «Cambiar» sustituye; una opción aparte, «También llevo…», añade.
- En «Registrar uso», dejar Día y Nota; las horas, bajo «Añadir horas».

## 4. Medir la precisión

**Me gusta**
- Un botón enorme y la hora de referencia en grande.
- Avisa con honestidad de que no sustituye a un relojero.
- Cancelar no deja rastro.

**No entiendo**
- «Espera a que el segundero llegue a las 12». ¿Cuál? Encima hay un reloj dibujado cuyo segundero también se mueve. Este es el error más probable de toda la app.
- «SYNC», en inglés y sin explicar.
- ¿Tengo que poner antes el reloj en hora? (No al segundo, pero debe estar a menos de 30 s: eso no se dice.)
- Si pongo el reloj en hora entre dos mediciones, el cálculo sale mal **[código, `TimingEngine.unwrap`]** y nadie me avisa.
- ¿Cuándo vuelvo a medir? «Más tarde» no es una respuesta, y no se ofrece recordatorio.
- «+8,3 s/día»: ¿el más es bueno o malo? «± 0,1 · confianza Alta», «Posición», «Desgaste/uso», «Sesión»: no.
- En la ficha, «Precisión» y «Marcha actual» son lo mismo. «Reserva de marcha» usa «marcha» con otro sentido.

**Dónde abandonaría**
- Tras la primera medición. No veo ningún resultado y queda un «Medición a medias: toma otra lectura» que suena a que hice algo mal.

**Propuesta**
- Antes de la primera vez, tres pasos ilustrados: «1. Tu reloj, en marcha y aproximadamente en hora. 2. Mira **su** segundero. 3. Pulsa cuando toque las 12. No muevas la corona hasta la segunda medición.»
- Botón «AHORA (Intro)» en lugar de «SYNC». El reloj dibujado, fuera o rotulado «Hora exacta».
- Al guardar: «Primer paso hecho. Vuelve mañana a esta hora. [Recordármelo]».
- Resultado en palabras, con la cifra debajo: «Adelanta 8 segundos al día · normal en un mecánico» y «+8,3 s/día».
- Elegir un solo término, «Precisión», en toda la interfaz.

## 5. Registrar un servicio

**Me gusta**
- El formulario empieza con cuatro campos.
- Leer una factura con Apple Intelligence, en el propio Mac y pidiendo revisar.
- En «Cuidado», «Marcar como hecha» con «Deshacer».

**No entiendo**
- «Servicio completo · dentro de 4 semanas»: ¿quién lo decidió? ¿Qué es un servicio? ¿Cuánto cuesta?
- «Registrar servicio» me suena a pedir cita. Es anotar algo ya hecho.
- «Marcar como hecha» frente a «Registrar servicio»: no sé cuál pulsar.
- «Hecha» en «Cuidado» y «hecho» en el formulario.

**Dónde abandonaría**
- Si no tengo factura ni sé el tipo, cierro el formulario. El tipo viene preelegido como «Servicio completo», así que guardaría datos falsos sin querer.

**Propuesta**
- «Anotar revisión hecha» en lugar de «Registrar servicio»; «Ya está» o «Posponer» para el aviso.
- Una línea de ayuda por tipo («Cambio de pila: solo relojes de cuarzo») y ocultar los que no correspondan al movimiento.
- En cada aviso, «¿Por qué? Lo pusiste el…» y «No me avises de esto».

## 6. Adjuntar una factura

**Me gusta**
- «Faltan papeles en 6 relojes» con un «Añadir…» directo y tipo adivinado.
- «Tus originales no cambian». Arrastrar PDF o imágenes.

**No entiendo**
- Hay varios caminos (Documentos, Archivos del reloj, dentro del servicio con «Más detalles», Cuidado) y en la ficha la pestaña se llama «Archivos», no «Documentos».
- Dentro de un servicio nuevo, «Adjuntar archivos…» está escondido tras «Más detalles». Solo se ve arriba «Leer una factura…», y solo si hay Apple Intelligence **[código]**.
- El aviso de papeles que faltan no tiene «No la tengo». Un reloj heredado me lo reprochará siempre, en «Documentos» y en «Cuidado».
- La miniatura del PDF sale en blanco (puede ser cosa de los datos de muestra).

**Propuesta**
- Un «Añadir factura o garantía» visible en la ficha, sin entrar en pestañas, con zona para soltar.
- «Archivos» → «Fotos y papeles».
- «No la tengo / No aplica» en cada falta, y el bloque plegable.

## 7. Deseados

**Me gusta**
- Las tarjetas: foto, precio, curva y objetivo. Muy claras.
- «Mover a mi colección…», con confirmación que explica qué pasa, y abre los datos de compra.

**No entiendo**
- La barra de progreso va casi llena cuando aún faltan 1.900 €. ¿Llena es bueno?
- «Más cerca del objetivo» suena a filtro, no a orden.
- «La estimación es lo que vale… según tu propia investigación»: no tengo investigación. Si el catálogo sabe el precio, que lo ponga.
- «Los avisos se comprueban al guardar una valoración manual. Bezel actualiza el precio anunciado cuando hay datos de mercado.» No sé si me avisará. Ajustes dice otra cosa (también con precios de Dials).
- Nombres: «Colección deseada» (barra), «Deseados» (título), «Nuevo reloj deseado». Además se llega desde la barra y desde el selector de «Relojes».

**Propuesta**
- Un solo nombre: «Deseados».
- Sustituir la barra por «Faltan 1.900 € (baja un 9 %)», y en verde «Ya está a tu precio».
- Aviso: «Te avisaré cuando baje a tu precio (se comprueba con Bezel abierta).»

## 8. Vender

**Me gusta**
- El historial se conserva y se puede restaurar.

**No entiendo**
- **No encuentro cómo vender.** Ni en la ficha ni en el menú «Reloj»: solo con clic derecho en galería o lista («Marcar como vendido») **[código, `WatchContextMenu`]**.
- Se ejecuta al instante: sin confirmación, precio, fecha ni comprador. El reloj desaparece.
- No sé cuánto gané o perdí.
- «Vendido» también contiene los archivados. ¿Qué diferencia hay entre «Archivar», «Vendido» y «Eliminar…»?
- Un reloj vendido sale del informe del seguro (bien), pero nadie lo dice.

**Dónde abandonaría**
- Lo borraría con «Eliminar…», que se lleva documentos e historial. Es el peor desenlace posible.

**Propuesta**
- En la ficha, un menú «•••» con «He vendido este reloj…», «Archivar», «Eliminar…».
- Hoja de venta: precio, fecha, a quién, y resultado «Ganaste 600 €». Botón «Deshacer».
- Pestaña «Ya no los tengo», con la etiqueta «Vendido» o «Archivado» en cada uno.
- En el diálogo de eliminar: «¿Lo has vendido? Mejor márcalo como vendido».

## 9. Copia de seguridad

**Me gusta**
- «Un solo archivo con todo», la verificación antes de guardar, la contraseña con aviso claro y «Restaurar solo añade lo que falta». Muy bien pensado.

**No entiendo**
- Está en Ajustes › Datos y copia de seguridad y en Archivo, con otro nombre («Guardar copia…» / «Guardar una copia…»). Nada me lo recuerda.
- No se ve cuándo hice la última.
- Sin contraseña, el archivo es un `.json`; con ella, `.bezelbackup`. Parecen cosas distintas **[código]**.
- «Mostrar la carpeta de datos en el Finder» invita a tocar lo que no se debe.

**Dónde abandonaría**
- No llego a hacerla. No sé que existe hasta que pierdo el Mac.

**Propuesta**
- «Última copia: nunca» en Ajustes, y un aviso suave en «Hoy» a partir del primer documento o cada 30 días.
- Misma extensión siempre. Sugerir guardarla en iCloud Drive o en un disco externo.

## 10. Informe para el seguro

**Me gusta**
- PDF con foto, número de serie y valores; sin ganancias, y monedas separadas.

**No entiendo**
- **Solo está en el menú Archivo › Exportar.** Ni «Estadísticas», ni «Documentos», ni la ficha lo ofrecen.
- Dos casi iguales: «Inventario para el seguro (CSV)» e «Informe para el seguro (PDF)».
- «Valor asegurado» se rellena en «Opcional». Si no lo hice, el PDF encabeza con «Valor asegurado 0 €» **[código, `CollectionPDF.header`]**. Ante una aseguradora eso es dañino.
- El pie dice que los valores estimados «son tus propias estimaciones», pero pueden venir de Dials **[código]**.
- No aparece mi nombre ni puedo elegir relojes; las facturas no se adjuntan.

**Propuesta**
- Botón «Informe para el seguro…» en «Documentos» y en «Estadísticas».
- Antes de exportar, repaso: «Faltan número de serie (2), foto (1), valor asegurado (3) · Completar / Exportar así».
- Omitir «Asegurado» si no hay ninguno. Campo para el titular. Opción «Incluir facturas».

---

## Textos confusos, en inglés o incoherentes

| Hoy | Dónde | Propuesta |
|-----|-------|-----------|
| SYNC | Medición, ajustes, ayuda | AHORA |
| «Show All 37» (sin traducir) **[código, `WatchValueTab`]** | Historial de valoraciones, con más de 12 | «Mostrar los 37» |
| Marcha / Precisión / Medición | Toda la app | «Precisión», y «adelanta/atrasa» |
| Revisar marcha / Revisión pronto | Etiquetas de la galería | «Se desajusta» / «Toca revisión» |
| Medición a medias: toma otra lectura | Hoy, Cuidado | «Falta la segunda medición» |
| Ganancia/pérdida latente · Capital invertido | Estadísticas | «Si vendieras hoy» · «Has pagado» |
| Valor (estimado, de mercado, asegurado) | Ficha | Decir siempre cuál y de dónde sale |
| Dials | Ajustes, ayuda, pie de foto | «precios anunciados en la web Dials» |
| Web Archive de Watch Collection | Importar desde Chrono24 | Flujo para expertos; dejarlo en un submenú avanzado, con capturas |
| CSV | Primer arranque, menús | «hoja de cálculo» |

Los «Sample Retailer», «Stainless steel», «Black» o «Insurance Valuation.pdf» de las capturas parecen datos de muestra, no interfaz. Aun así, si las capturas se enseñan a alguien, conviene traducirlos.

## Otras cosas que me despistan

- **Cuentas que no cuadran:** Hoy dice 4 cosas; Cuidado dice 2 ahora (y lista otras 2 en «Próximos 90 días»). Propuesta: «2 para ahora y 2 próximas» en los dos sitios.
- **Hublot:** badge «Atención», pero la primera línea dice «dentro de ±15 s/día» y la segunda «La precisión es estable entre mediciones», seguida de «La marcha ha cambiado de forma notable». Dar una conclusión y una acción: «Se está adelantando cada vez más. Coméntalo con un relojero.»
- **Acciones solo con clic derecho:** comparar, vender, borrar una valoración o un día de uso, editar documentos. Cada una necesita un botón visible o un «•••».
- **Buscar:** los resultados son una lista sin fotos con iconos de reloj genéricos sobre «Hoy». Poner miniatura y destacar la primera coincidencia.
- **Ayuda:** solo en el menú (⌘?) y sin glosario. Añadir un «?» junto a cada término y un apartado «Palabras de relojería».
- **Ventana pequeña:** en «Hoy» la tarjeta del reloj ocupa toda la pantalla y las tareas quedan fuera. Reducir su altura.

## Lo que no tocaría

Las fotos grandes sobre fondo suave, la tipografía con serifa de los títulos, el «¿Qué llevas puesto?», las tres cifras de la ficha (Valor, Precisión, Uso), las preguntas de «Estadísticas» («¿Qué me pongo de verdad?») y el cuidado con la privacidad.
