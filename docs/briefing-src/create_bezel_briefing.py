import sys
from pathlib import Path
from reportlab.pdfgen import canvas
from reportlab.lib.colors import HexColor
from reportlab.pdfbase import pdfmetrics
from reportlab.pdfbase.ttfonts import TTFont
from reportlab.platypus import Paragraph
from reportlab.lib.styles import ParagraphStyle
HERE=Path(__file__).parent
OUT=Path(sys.argv[1])
W,H=595.276,841.89
for n,f in [('Text','Arial.ttf'),('Bold','Arial Bold.ttf'),('Display','Arial Black.ttf')]:
    pdfmetrics.registerFont(TTFont(n,'/System/Library/Fonts/Supplemental/'+f))
pdfmetrics.registerFontFamily('Text',normal='Text',bold='Bold')
C=dict(ink='#14213D',muted='#5B6578',blue='#2F6BF2',teal='#2DB5B0',navy='#0C1730',mint='#9FD8F5',pale='#E9EEF8',paper='#F3F5FA',white='#FFFFFF',line='#D8DEEA',dim='#B7C3DC',gold='#D9B96B')
TOTAL=14
c=canvas.Canvas(str(OUT),pagesize=(W,H))
c.setTitle('Bezel | Briefing de producto');c.setAuthor('Bezel')
c.setSubject('Qué es Bezel, qué hace y en qué estado está. 19 de noviembre de 2026.')
page=0;over=[]
def col(k):return HexColor(C.get(k,k))
def box(x,y,w,h,k='paper',r=0):
    c.setFillColor(col(k))
    (c.roundRect(x,H-y-h,w,h,r,fill=1,stroke=0) if r else c.rect(x,H-y-h,w,h,fill=1,stroke=0))
def line(x,y,a,b,k='line',w=1):
    c.setStrokeColor(col(k));c.setLineWidth(w);c.line(x,H-y,a,H-b)
def t(s,x,y,size=12,k='ink',f='Text'):
    c.setFillColor(col(k));c.setFont(f,size);c.drawString(x,H-y-size,s)
def p(s,x,y,w,size=12,k='ink',lead=None,f='Text'):
    q=Paragraph(s,ParagraphStyle('p',fontName=f,fontSize=size,leading=lead or size*1.4,textColor=col(k)))
    _,h=q.wrap(w,900);q.drawOn(c,x,H-y-h);over.append((page,y+h,s[:40]));return y+h
def start(sec,dark=False):
    global page
    page+=1;box(0,0,W,H,'navy' if dark else 'white')
    t('Bezel',36,24,20,'white' if dark else 'ink','Bold')
    t(sec.upper(),236,35,7.5,'dim' if dark else 'muted','Bold')
    line(36,66,559,66,'dim' if dark else 'line',.6)
    t('BRIEFING DE PRODUCTO  /  NOV 2026',36,811,7,'dim' if dark else 'muted')
    t(f'{page:02d} / {TOTAL}',521,811,7,'dim' if dark else 'muted')
def title(s,sub,dark=False):
    p(s,36,96,523,33,'white' if dark else 'ink',38,'Display')
    p(sub,36,193,523,12,'dim' if dark else 'muted',17)
def note(s,dark=False):p(s,36,762,523,8,'dim' if dark else 'muted',11)
def chip(s,x,y,w):
    box(x,y,w,25,'pale',12);t(s,x+11,y+7,8,'blue','Bold')
def step(n,h,b,y,dark=False):
    t(n,36,y,25,'mint' if dark else 'blue','Bold')
    t(h,100,y+2,16,'white' if dark else 'ink','Bold')
    p(b,100,y+28,459,10.5,'dim' if dark else 'muted',15)
def callout(h,b,y,dark=False,hh=88):
    box(36,y,523,hh,'navy' if dark else 'pale',16)
    t(h,58,y+18,15,'white' if dark else 'blue','Bold')
    p(b,58,y+42,479,10,'dim' if dark else 'muted',14.5)
def cols(items,y,dark=False):
    w=250
    for i,(h,b) in enumerate(items):
        x=36+i*(w+23)
        t(h,x,y,16,'mint' if dark else 'blue','Bold')
        p(b,x,y+26,w,10.5,'dim' if dark else 'muted',15)
def shot(path,x,y,w,r=10):
    from PIL import Image
    im=Image.open(HERE/path);h=w*im.height/im.width
    c.saveState();q=c.beginPath();q.roundRect(x,H-y-h,w,h,r);c.clipPath(q,stroke=0,fill=0)
    c.drawImage(str(HERE/path),x,H-y-h,w,h);c.restoreState()
    c.setStrokeColor(col('line'));c.setLineWidth(.8);c.roundRect(x,H-y-h,w,h,r,fill=0,stroke=1)
    return y+h
def finish():c.showPage()

# 1 cover
page+=1;box(0,0,W,H,'navy')
t('Bezel',36,24,20,'white','Bold');t('LA IDEA · LA EXPERIENCIA · EL PRODUCTO',236,35,7.5,'dim','Bold')
line(36,66,559,66,'dim',.6)
t('RELOJES. SALUD. COLECCIÓN.',36,100,8.5,'mint','Bold')
p('Tu colección.<br/>Bajo control.',36,128,523,42,'white',48,'Display')
p('Cuida lo que tienes. Entiende lo que vale.<br/>Mide cómo marcha cada reloj.',36,250,523,16,'mint',23)
c.drawImage(str(HERE/'dial.png'),150,330,300,300,mask='auto') if False else None
box(150,330,300,300,'white',150)
c.drawImage(str(HERE/'dial.png'),150,H-330-300,300,300,mask='auto')
line(36,700,559,700,'dim',.6)
p('La app de macOS para coleccionistas<br/>de relojes. Local, privada y sin cuentas.',36,716,330,13,'white',19)
t('19.11.2026',470,730,9,'dim')
t('BRIEFING DE PRODUCTO  /  NOV 2026',36,811,7,'dim');t(f'01 / {TOTAL}',521,811,7,'dim')
finish()

# 2
start('01 / Qué es Bezel')
title('Un reloj es más<br/>que una caja.','Bezel reúne en un solo sitio lo que un coleccionista necesita saber de cada pieza.')
step('01','Saber qué tienes','Marca, modelo, referencia, serie, estado, caja y papeles, fotos y notas. La ficha completa de cada reloj.',290)
step('02','Saber cómo está','Mide la marcha con la propia esfera, registra revisiones y recibe avisos antes de que toque un servicio.',400)
step('03','Saber qué vale','Valor estimado, capital invertido, ganancia o pérdida y evolución, siempre con datos que el usuario controla.',510)
callout('Hecha para Mac, hecha para uno.','App nativa de SwiftUI y SwiftData. Los datos viven en el Mac del usuario: sin cuenta, sin servidor y sin suscripción.',650)
finish()

# audience
start('02 / Para quién es')
title('Para quien<br/>cuida su colección.','Bezel está pensada para el coleccionista que quiere orden, no una red social.')
step('01','Varias piezas, una sola vista','Quien tiene tres, diez o treinta relojes y ya no los controla con una hoja de cálculo.',290)
step('02','Quien se fija en la marcha y el servicio','Quien quiere saber cómo corre cada reloj y cuándo toca revisarlo, sin comprar un aparato.',400)
step('03','Quien valora la privacidad','Sin cuenta, sin servidor, con modo privado y copias cifradas. Los datos no salen del Mac.',510)
callout('Lo que Bezel no es.','No es una tienda ni una plataforma de compraventa, ni un servicio de tasación: los valores son estimaciones del propio usuario.',650)
finish()

# 3
start('03 / Resumen y colección')
title('Todo lo que tienes.<br/>De un vistazo.','Una barra lateral con tres grupos y ocho secciones para moverse sin perderse.')
yb=shot('shots/resumen.png',36,245,523)
t('CAPTURA REAL · DATOS DE MUESTRA',36,yb+8,7.5,'blue','Bold')
cols([('Mis relojes','Galería o tabla, ficha con pestañas (resumen, valor, medición, servicio, documentos, fotos, historial) y ventana propia por reloj.'),('Resumen, deseos y comparador','Valor, capital y ganancia con lista de atención. Colección deseada con precio objetivo. Comparar hasta cinco relojes.')],620)
note('Los relojes vendidos se conservan solo como historial: la app no incluye compraventa.')
finish()

# 4
start('04 / Medición de la marcha')
title('Mide tu reloj.<br/>Sin aparatos.','Pulsa SYNC cuando el segundero llegue a las 12. Bezel calcula la desviación diaria.')
yb=shot('shots/medicion.png',36,232,523)
t('CAPTURA REAL · DATOS DE MUESTRA',36,yb+8,7.5,'blue','Bold')
step('01','Regresión, no un par de puntos','Ajuste por mínimos cuadrados sobre todas las lecturas, con rechazo de atípicos (Theil–Sen) y continuidad entre lecturas.',525)
step('02','Confianza honesta','Cada lectura arrastra ~0,3 s de error humano. Sesiones cortas (&lt;12 h) salen con confianza baja.',605)
step('03','Por posición y tendencia','Marcha por posición, promedios de 30, 90 y 365 días y aviso si la marcha se acelera o se frena.',675)
note('Estima cómo funcionó el reloj para el usuario; no sustituye a una cronocomparadora ni a un relojero.')
finish()

# 5
start('05 / Mantenimiento y salud')
title('Cada reloj,<br/>con su historial.','Revisiones, recordatorios y documentos, sin papeles perdidos.')
chip('ESTADO DE SALUD · EXPLICADO',36,255,230)
for i,(s,d) in enumerate([('Excelente','Marcha dentro de ±6 s/día'),('Bueno','Hasta ±15 s/día'),('Atención','Marcha alta, inestable o revisión vencida')]):
    x=36+i*179;box(x,300,165,90,'pale' if i<2 else 'gold',16);t(s,x+16,318,15,'ink','Bold');p(d,x+16,344,135,9.5,'ink',13)
step('01','Historial de servicio','Revisiones, pulidos, pruebas de estanqueidad, garantía y adjuntos de cada intervención.',430)
step('02','Recordatorios locales','Servicio completo, prueba de agua o fin de garantía. Aviso a las 9:00, con antelación configurable.',520)
step('03','Documentos','Facturas, garantías, certificados e informes. Arrastrar PDF o imágenes, Quick Look y búsqueda.',610)
note('Sin puntuación opaca: cada estado trae sus razones, y nunca diagnostica causas (magnetismo, lubricación).')
finish()

# 6
start('06 / Valor y análisis')
title('Qué vale.<br/>Qué ha ganado.','Cifras que responden lo que un coleccionista se pregunta de verdad.')
cols([('Valor','Valor estimado, capital invertido, ganancia o pérdida y evolución. Solo cuentan relojes con datos suficientes y misma divisa.'),('Uso','Días de uso, reparto por reloj, menos usados y coste por uso: precio dividido entre cada día llevado.')],270)
cols([('Precisión','Más preciso y más estable, solo con sesiones de confianza media o alta.'),('Composición','Por movimiento, adquisiciones por año, mayor revalorización y mayor depreciación.')],410)
callout('Un valor es una estimación.','Nunca se presenta como precio de transacción. Los totales van por divisa, sin conversión inventada.',560,False,92)
note('Hoy no hay proveedor de mercado conectado: los valores los introduce el usuario y cada cambio queda en el historial.')
finish()

# 7 dark
start('07 / Privacidad y control',True)
title('Tus datos.<br/>En tu Mac.','Local primero: nada sale del equipo si el usuario no lo decide.',True)
cols([('01  Sin servidor','Sin cuentas ni sincronización. CloudKit está desactivado por diseño hasta que se opte por él.'),('02  Modo privado','Difumina precios y valores en toda la app (Mayús+Cmd+H), útil al compartir pantalla.')],270,True)
cols([('03  Spotlight sin precios','Se indexan marca, modelo y referencia. Nunca valores.'),('04  IA en el dispositivo','Lee facturas de servicio y resume la colección con el modelo de Apple, sin enviar texto fuera.')],400,True)
box(36,570,523,130,'#16264A',16)
t('Copias cifradas',58,588,15,'white','Bold')
p('AES-256-GCM con clave derivada por PBKDF2-HMAC-SHA256. Cada copia se vuelve a leer al guardarla para comprobar su contenido. Sin recuperación: una frase perdida es una copia perdida.',58,614,479,10,'dim',14.5)
note('Los datos de desarrollo usan un almacén aparte, con relojes de muestra, para que no se mezclen con los reales.',True)
finish()

# 8
start('08 / Integración con macOS')
title('Parte del Mac,<br/>no una isla.','Accesos rápidos para registrar y consultar sin abrir la ventana principal.')
steps=[('Barra de menús','Ver qué reloj llevas y registrar el uso del día.'),('Acciones rápidas y búsqueda global','Saltar a cualquier reloj, sección o acción desde el teclado.'),('Atajos y Siri','Registrar uso hoy, reloj del día y valor de la colección.'),('Touch Bar nativa','Navegación y acciones, sin perder la de edición del sistema.'),('Widgets','Colección, reloj de hoy y próximo servicio. Preparados, desactivados por defecto.')]
for i,(h,b) in enumerate(steps):
    y=270+i*86;t(f'0{i+1}',36,y,25,'blue','Bold');t(h,100,y+2,15,'ink','Bold');p(b,100,y+26,459,10.5,'muted',15)
note('Los widgets necesitan el App Group, que exige firmar con un equipo de desarrollo; hoy se firma ad hoc.')
finish()

# more features
start('09 / Más funciones')
title('Lo que no<br/>conviene olvidar.','Funciones de uso diario que completan el flujo.')
rows=[('Registro de uso','Marca el reloj que llevas hoy desde la barra de herramientas o la barra de menús, o registra otro día con hora opcional. Días llevados, últimos 90 días y reparto del año.'),('Alertas de precio','En la colección deseada, aviso al alcanzar el precio objetivo o ante un cambio de valor relevante. Solo al registrar un valor: no vigilan el mercado.'),('Importar y exportar','CSV con vista previa antes de guardar, separadores y formatos de número habituales en inglés y español. Si algo falla, no se guarda nada.'),('Búsqueda global','Por marca, modelo, referencia o apodo, también desde Spotlight y las acciones rápidas.'),('Fotos y notas','Foto principal, galería y notas con fecha por reloj.')]
for i,(a,b) in enumerate(rows):
    y=265+i*92;line(36,y-12,559,y-12);t(a,36,y,14,'blue','Bold');p(b,230,y-2,329,10.5,'muted',15)
finish()

# 9
start('10 / Detalles que se notan')
title('Cuidado.<br/>Sin ruido.','Una interfaz que reacciona al reloj y al momento del día.')
cols([('Fondo vivo','Degradado que cambia con el momento del día y se tiñe con el color de la esfera de la foto.'),('Reducir movimiento','Respeta el ajuste del sistema; desactiva fondo y vibración háptica.')],270)
cols([('Sorpréndeme','Sugiere qué reloj llevar, dando más peso a los que llevan más tiempo parados.'),('Accesibilidad','El estado nunca depende solo del color: lleva símbolo y texto. Gráficas con descripción.')],400)
cols([('Informes','CSV con importación y vista previa, PDF de la colección y copia completa en JSON.'),('Idiomas','Inglés y español, con unas 800 cadenas traducidas.')],530)
finish()

# 10
start('11 / Calidad técnica')
title('Hecha con rigor.','Código en Swift 6, pensado para crecer sin romper datos.')
rows=[('Plataforma','macOS 27, SwiftUI + SwiftData, Swift 6'),('Código','Unas 19.600 líneas de Swift entre app, widgets y pruebas'),('Pruebas','240 pruebas en 26 suites (motor de medición, importación y restauración, persistencia, rendimiento, fuzz). Ejecución completa del 19 de noviembre de 2026: todas pasan'),('Datos','Todo con valores por defecto y sin restricciones únicas, listo para CloudKit'),('Proveedor de mercado','Interfaz abstracta; hoy manual. Sin rastreo web')]
for i,(a,b) in enumerate(rows):
    y=270+i*80;line(36,y-14,559,y-14);t(a.upper(),36,y,8,'blue','Bold');p(b,200,y-2,359,11.5,'ink',16)
note('Cifras del repositorio y de una ejecución local de pruebas el 19 de noviembre de 2026.')
finish()

# 12 status
start('12 / Alcance actual')
title('La base está creada.<br/>El mercado, por conectar.','Estado del producto a 19 de noviembre de 2026.')
rows=[('DISPONIBLE EN LOCAL','Gestionar y medir','Colección, deseos, medición, servicio, documentos, uso, estadísticas, informes y copias cifradas.'),('PREPARADO · DESACTIVADO','Widgets y datos de mercado','Widgets listos pero sin firmar con equipo. Interfaz de proveedor preparada sin servicio conectado.'),('PENDIENTE DE DEFINIR','Sincronización y distribución','iCloud/CloudKit opcional, firma, notarización y conversión de divisas.')]
for i,(a,h,b) in enumerate(rows):
    y=270+i*115;line(36,y-14,559,y-14);t(a,36,y,8,'blue','Bold');p(h,36,y+22,200,17,'ink',21,'Bold');p(b,260,y+22,299,11,'muted',16)
callout('Dónde está el código.','Casi todo lo descrito aquí vive en la rama feature/ada-inspired-improvements y está sin confirmar (commit) en el repositorio; la rama main solo contiene la versión inicial.',625,False,95)
note('Base documental: código fuente, README de widgets y pruebas del repositorio. Estructura editorial inspirada en el briefing de Swingder.')
finish()

# 13 roadmap
start('13 / Siguientes pasos')
title('Lo que falta<br/>por decidir.','Pasos que se desprenden del estado del código y puntos que requieren decisión del responsable del producto.')
rows=[('01','Cerrar la validación','Revisar la app en uso real y sustituir los esquemas por capturas oficiales. Las pruebas automáticas ya pasan completas.'),('02','Activar los widgets','Firmar con un equipo de desarrollo y añadir el App Group.'),('03','Conectar valores de mercado','Elegir un proveedor con licencia. Hoy el valor es manual y no hay rastreo web.')]
for i,(n,h,b) in enumerate(rows):
    step(n,h,b,290+i*95)
callout('Por definir por el responsable.','Hoja de ruta con fechas, modelo comercial (precio, licencia o gratuita) y análisis de competencia: el repositorio no contiene esa información y no se ha supuesto.',600,True,100)
finish()
c.save()
print([o for o in over if o[1]>755],page)
