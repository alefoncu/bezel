import json, math
D=dict(bg='#0B111E',side='#0F1626',card='#131B2C',card2='#1D273D',line='#2A3753',ink='#EEF3FB',mute='#9AA8C2',acc='#8DB8F7',on='#07152C',red='#EC7A68',amber='#E3A857',green='#86C694',stage1='#2D3B5A',stage2='#111928')
def dial(size, face, ring='#C9C6BF', accent='#8DB8F7'):
    ticks=''.join(f'<line x1="50" y1="21" x2="50" y2="{27 if i%3==0 else 24}" stroke="#E9E4DA" stroke-width="{2 if i%3==0 else 1}" transform="rotate({i*30} 50 50)"/>' for i in range(12))
    return f'<svg width="{size}" height="{size}" viewBox="0 0 100 100" aria-hidden="true"><rect x="33" y="0" width="34" height="24" rx="3" fill="#6F7A8F"/><rect x="33" y="76" width="34" height="24" rx="3" fill="#6F7A8F"/><circle cx="50" cy="50" r="38" fill="{ring}"/><circle cx="50" cy="50" r="33" fill="{face}"/>{ticks}<line x1="50" y1="50" x2="34" y2="40" stroke="#F4F1EA" stroke-width="3" stroke-linecap="round"/><line x1="50" y1="50" x2="71" y2="37" stroke="#F4F1EA" stroke-width="2" stroke-linecap="round"/><line x1="50" y1="55" x2="50" y2="23" stroke="{accent}" stroke-width="0.8"/><circle cx="50" cy="50" r="2.4" fill="{accent}"/><rect x="87" y="46" width="5" height="8" rx="1.5" fill="{ring}"/></svg>'
W=[('ROLEX','Submariner Date','14.650 €','+17,2 %','#1F5C41','Medir'),('OMEGA','Speedmaster Professional','6.900 €','+9,5 %','#141414','Revisión'),('ROLEX','Datejust 41','9.800 €','+10,1 %','#1E3A66',''),('ROLEX','GMT-Master II','17.800 €','+25,4 %','#141414',''),('VACHERON CONSTANTIN','Overseas','21.800 €','−7,2 %','#23487E',''),('TAG HEUER','Aquaracer','2450 €','−15,5 %','#2B2B2E','Puesto hoy'),('HUBLOT','Classic Fusion','4900 €','−27,9 %','#4A4A4C','Medir')]
serif="font-family:'Newsreader',ui-serif,Georgia,serif"
def stage(w,h,face,ds,r=18):
    return f'<div style="width:{w};height:{h}px;border-radius:{r}px;background:radial-gradient(ellipse at 50% 38%,{D["stage1"]},{D["stage2"]} 72%);display:flex;align-items:center;justify-content:center;flex-shrink:0">{dial(ds,face)}</div>'
def brand(t): return f'<span style="font-size:11px;letter-spacing:1.6px;color:{D["mute"]};font-weight:600">{t}</span>'
def btn(t,prim=False): return f'<button style="font:600 13px -apple-system,system-ui;padding:8px 16px;border-radius:99px;border:1px solid {D["acc"] if prim else D["line"]};background:{D["acc"] if prim else "transparent"};color:{D["on"] if prim else D["ink"]}">{t}</button>'
def shell(sel,title,body,h=820):
    nav=''.join(f'<div style="display:flex;justify-content:space-between;padding:8px 12px;border-radius:9px;font-size:13px;font-weight:{600 if n==sel else 500};background:{D["card2"] if n==sel else "transparent"};color:{D["acc"] if n==sel else D["ink"]}"><span>{n}</span><span style="color:{D["mute"]}">{c}</span></div>' for n,c in [('Hoy',''),('Relojes','7'),('Deseos','2'),('Cuidado','4'),('Estadísticas',''),('Archivo','4')])
    return f'''<div style="width:1280px;height:{h}px;display:flex;background:{D["bg"]};color:{D["ink"]};font-family:-apple-system,system-ui,sans-serif;overflow:hidden">
<div style="width:200px;background:{D["side"]};border-right:1px solid {D["line"]};padding:52px 10px 10px;box-sizing:border-box;display:flex;flex-direction:column;gap:2px"><div style="{serif};font-size:22px;padding:0 12px 16px">Bezel</div>{nav}</div>
<div style="flex:1;padding:28px 36px;box-sizing:border-box;display:flex;flex-direction:column;gap:22px;min-width:0"><div style="display:flex;justify-content:space-between;align-items:center"><h1 style="margin:0;{serif};font-weight:500;font-size:30px">{title}</h1><div style="display:flex;gap:10px"><div style="width:240px;padding:8px 14px;border-radius:99px;background:{D["card"]};font-size:13px;color:{D["mute"]}">Buscar en la colección</div>{btn("＋ Añadir reloj")}</div></div>{body}</div></div>'''
def card(inner,extra=''): return f'<div style="background:{D["card"]};border:1px solid {D["line"]};border-radius:18px;padding:20px;{extra}">{inner}</div>'
def task(face,name,why,col,b,prim=False,last=False):
    return f'<div style="display:flex;align-items:center;gap:14px;padding:12px 0;border-bottom:{"0" if last else "1px solid "+D["line"]}">{stage("52px",52,face,44,12)}<div style="flex:1;min-width:0"><div style="font-size:14px;font-weight:600">{name}</div><div style="font-size:12.5px;color:{col};margin-top:2px">{why}</div></div>{btn(b,prim)}</div>'
today_body=f'''<div style="display:flex;gap:18px;height:330px">
<div style="flex:1.45;border-radius:22px;background:radial-gradient(ellipse at 72% 45%,{D["stage1"]},{D["stage2"]} 70%);border:1px solid {D["line"]};display:flex;padding:30px;box-sizing:border-box">
<div style="flex:1;display:flex;flex-direction:column;justify-content:space-between"><span style="font-size:11px;letter-spacing:1.6px;color:{D["acc"]};font-weight:700">HOY EN TU MUÑECA</span><div>{brand("TAG HEUER")}<div style="{serif};font-size:40px;line-height:1.1;margin:6px 0">Aquaracer</div><div style="font-size:13px;color:{D["mute"]}">14 días este año · −2,7 s/día</div></div><div style="display:flex;gap:8px">{btn("Cambiar reloj",True)}{btn("Medir")}</div></div>{dial(260,"#2B2B2E")}</div>
{card(f'<span style="font-size:12px;color:{D["mute"]}">Valor de la colección</span><div style="{serif};font-size:52px;margin-top:6px">78.300 €</div><div style="color:{D["green"]};font-size:13px;font-weight:600">+3200 € desde la compra · +4,3 %</div><svg viewBox="0 0 300 110" width="100%" height="120" preserveAspectRatio="none" role="img" aria-label="Evolución del valor"><path d="M0 92 L30 88 L60 90 L90 74 L120 78 L150 60 L180 64 L210 44 L240 48 L270 30 L300 22 L300 110 L0 110Z" fill="#8DB8F7" opacity=".14"/><path d="M0 92 L30 88 L60 90 L90 74 L120 78 L150 60 L180 64 L210 44 L240 48 L270 30 L300 22" fill="none" stroke="#8DB8F7" stroke-width="2"/></svg><div style="display:flex;justify-content:space-between;font-size:12px;color:{D["mute"]}"><span>Último año</span><span style="color:{D["acc"]};font-weight:600">Ver estadísticas →</span></div>',"flex:1;box-sizing:border-box")}</div>
{card(f'<div style="display:flex;justify-content:space-between;align-items:baseline"><span style="{serif};font-size:20px">4 cosas por hacer</span><span style="font-size:12px;color:{D["acc"]}">Ver todo en Cuidado →</span></div>'+task("#1F5C41","Rolex Submariner Date","Medición a medias · toma otra lectura",D["amber"],"Medir",True)+task("#141414","Omega Speedmaster Professional","Revisión completa · dentro de 4 semanas",D["mute"],"Registrar")+task("#1E3A66","Rolex Datejust 41","Prueba de estanqueidad · en febrero",D["mute"],"Registrar",False,True))}'''
def gcard(w):
    badge=f'<span style="font-size:11px;font-weight:600;padding:3px 9px;border-radius:99px;border:1px solid {D["acc"] if w[5]=="Puesto hoy" else D["amber"]};color:{D["acc"] if w[5]=="Puesto hoy" else D["amber"]}">{w[5]}</span>' if w[5] else ''
    return f'<div style="background:{D["card"]};border:1px solid {D["line"]};border-radius:18px;overflow:hidden">{stage("100%",196,w[4],168,0)}<div style="padding:12px 14px 14px">{brand(w[0])}<div style="{serif};font-size:18px;margin:3px 0 8px;white-space:nowrap;overflow:hidden;text-overflow:ellipsis">{w[1]}</div><div style="display:flex;justify-content:space-between;align-items:center;min-height:22px"><span style="font-size:14px;font-weight:600">{w[2]} <span style="font-size:12px;color:{D["green"] if w[3][0]=="+" else D["mute"]}">{w[3]}</span></span>{badge}</div></div></div>'
watches_body=f'<div style="display:grid;grid-template-columns:repeat(4,minmax(0,1fr));gap:18px">{"".join(gcard(w) for w in W)}</div>'
def fig(t,v,s,col=None): return card(f'<div style="font-size:12px;color:{D["mute"]}">{t}</div><div style="{serif};font-size:32px;margin:4px 0;color:{col or D["ink"]}">{v}</div><div style="font-size:12.5px;color:{D["mute"]}">{s}</div>',"flex:1;padding:16px 20px")
def spec(a,b): return f'<div style="display:flex;justify-content:space-between;padding:10px 0;border-bottom:1px solid {D["line"]};font-size:13px"><span style="color:{D["mute"]}">{a}</span><span>{b}</span></div>'
detail_body=f'''<div style="display:flex;gap:26px">{stage("400px",430,"#141414",360,22)}<div style="flex:1;display:flex;flex-direction:column;gap:14px">{brand("OMEGA")}<div style="{serif};font-size:42px;line-height:1.05">Speedmaster Professional</div><div style="font-size:13px;color:{D["mute"]};font-family:ui-monospace,monospace">310.30.42.50.01.001 · 2020 · Calibre 3861</div><div style="display:flex;gap:8px">{btn("Usar hoy",True)}{btn("Medir")}{btn("Registrar…")}</div>
<div style="display:flex;align-items:center;justify-content:space-between;background:#2A2620;border:1px solid #5A4522;border-radius:14px;padding:12px 16px;font-size:13.5px;font-weight:600"><span>Revisión completa · dentro de 4 semanas</span>{btn("Registrar servicio")}</div>
<div style="display:flex;gap:12px">{fig("Valor","6900 €","+600 € desde la compra")}{fig("Marcha","+3,7 s/d","Excelente",D["green"])}{fig("Este año","24 días","Último: hace 2 semanas")}</div></div></div>
<div style="display:flex;gap:4px;background:{D["card"]};border-radius:99px;padding:4px;align-self:flex-start">{"".join(f'<span style="padding:6px 18px;border-radius:99px;font-size:13px;font-weight:600;background:{D["card2"] if i==0 else "transparent"}">{t}</span>' for i,t in enumerate(["Resumen","Valor","Cuidado","Archivo"]))}</div>
<div style="display:grid;grid-template-columns:repeat(2,minmax(0,1fr));column-gap:40px">{spec("Caja","42 mm · acero")}{spec("Esfera","Negra")}{spec("Brazalete","Acero")}{spec("Reserva de marcha","50 h")}{spec("Hermeticidad","50 m")}{spec("Caja y papeles","Original · reposición")}</div>'''
def bucket(t,col,rows): return f'<div><div style="font-size:11px;letter-spacing:1.6px;font-weight:700;color:{col};margin:0 0 8px">{t}</div>{card("".join(rows),"padding:4px 20px")}</div>'
care_body=f'''<div style="display:flex;gap:22px;align-items:flex-start"><div style="flex:1;display:flex;flex-direction:column;gap:20px">
{bucket("AHORA",D["amber"],[task("#1F5C41","Rolex Submariner Date","Medición a medias · toma otra lectura",D["mute"],"Medir",True),task("#4A4A4C","Hublot Classic Fusion","La marcha pasó de +3,8 a +7,9 s/día",D["mute"],"Medir",False,True)])}
{bucket("PRÓXIMOS 90 DÍAS",D["mute"],[task("#141414","Omega Speedmaster Professional","Revisión completa · 22 ene",D["mute"],"Marcar como hecha"),task("#1E3A66","Rolex Datejust 41","Prueba de estanqueidad · 24 feb",D["mute"],"Marcar como hecha",False,True)])}</div>
<div style="width:300px;display:flex;flex-direction:column;gap:14px">{card(f'<div style="{serif};font-size:18px;margin-bottom:4px">Precisión</div>'+"".join(spec(a,f'<span style="color:{c}">{b}</span>') for a,b,c in [("Overseas","+0,1 s/d",D["green"]),("Submariner","+0,7 s/d",D["green"]),("Datejust 41","−1,4 s/d",D["green"]),("Classic Fusion","+8,3 s/d",D["amber"])]))}{card(f'<div style="font-size:14px;font-weight:600">Faltan papeles en 6 relojes</div><div style="font-size:12.5px;color:{D["mute"]};margin:6px 0 12px">Facturas y garantías para el seguro.</div>'+btn("Completar archivo"))}</div></div>'''
boards=[('Main','Hoy','Hoy','Buenas tardes',today_body),('Relojes','Relojes','Relojes','Relojes',watches_body),('Ficha','Ficha del reloj','Relojes','‹ Relojes',detail_body),('Cuidado','Cuidado','Cuidado','Cuidado',care_body)]
idx={"v":3,"createdOnFiles":{"v":1,"at":"2026-12-24T13:00:00Z"},"title":"Bezel — rediseño v2","launch":{"view":"canvas"},"pages":[],"boards":{},"order":[],"notes":{},"designSystems":[]}
for i,(f,t,sel,h1,body) in enumerate(boards):
    html=f'''<!doctype html>
<html lang="es">
<head>
<meta charset="utf-8">
<title>{t}</title>
<script src="./support.js"></script>
</head>
<body>
<x-dc>
<helmet>
<link href="https://fonts.googleapis.com/css2?family=Newsreader:opsz,wght@6..72,400;6..72,500&display=swap" rel="stylesheet">
<style>body{{margin:0}}</style>
</helmet>
{shell(sel,h1,body)}
</x-dc>
<script type="text/x-dc" data-dc-script data-props='{{"$preview":{{"width":1280,"height":820}}}}'>
class Component extends DCLogic {{ renderVals() {{ return {{}}; }} }}
</script>
</body>
</html>
'''
    open(f'project/{f}.dc.html','w').write(html)
    idx["boards"][f+'.dc.html']={"x":(i%2)*1360,"y":(i//2)*940,"w":1280,"h":820,"title":t}
    idx["order"].append(f+'.dc.html')
json.dump(idx,open('project/canvas.json','w'))
