// Cross-section of the offline A380 build. Only numeric cargo settings come
// from the draft. The measured box vertices and crew positions stay immutable.
import snapshot from './game-sections.json'
export function previewGameSection(element,config){
 const tree=element.attachShadow({mode:'open'})
 const S={...snapshot},html=id=>tree.getElementById(id)
 function buttons(root,labels,active,action){
  html(root).replaceChildren(...labels.map((value,i)=>{
   const b=document.createElement('button')
   b.textContent=value;b.type='button';b.setAttribute('aria-pressed',String(active===i))
   b.onclick=()=>action(i)
   return b
  }))
 }
 tree.innerHTML="<style>:host{--ink:#132f40;--mut:#506870;--line:#cbd9db;--sea:#006e70;display:block;font:14px/1.6 system-ui,\"Microsoft YaHei\",sans-serif;color:var(--ink);user-select:text}\n*{box-sizing:border-box}\n.row,.playback,.tabs{display:flex;align-items:center;gap:8px;flex-wrap:wrap}\n.row{justify-content:space-between}.playback{flex-wrap:nowrap}.playback input{width:100%;accent-color:var(--sea)}\n.kicker{color:#176964;font:700 11px/1.6 monospace;letter-spacing:1px}\nh2,h3,p{margin:0}h2{font-size:21px}h3{font-size:16px}\nbutton{border:1px solid var(--line);color:var(--ink);border-radius:7px;padding:6px 10px;cursor:pointer;background:white;font:inherit;font-size:13px}\nbutton:hover,button[aria-pressed=true]{background:var(--sea);color:white;border-color:var(--sea)}\n.small{font-size:13px;color:var(--mut)}.panel{margin-top:10px}\n#sliceHint{margin-top:10px}.num{font-family:ui-monospace,Consolas,monospace}\n@media(max-width:825px){.cutPanel{padding:2px!important}.cutConfig{margin-top:6px!important}#sliceHint{min-height:0}}\n.cutPanel{display:grid;grid-template-columns:1fr 1.12fr;gap:clamp(16px,3vw,38px);align-items:center}\n.cutMain{background:#f0f6f6;border-radius:9px;grid-area:1/1;padding:9px 0 15px}\n.cutInfo{min-width:0;grid-area:1/2}\n#sliceMap,#sliceSide{width:100%;display:block}\n#sliceMap{height:clamp(378px,39vw,468px)}\n#sliceSide{margin:14px 0 0;border-radius:8px;cursor:crosshair}\n#sliceX{font-size:15px;font-weight:700;color:var(--sea)}\n.cutPlay{margin-top:0}.cutPlay input{min-width:0}\n.cutKey,.cutLegend{display:flex;flex-wrap:wrap;align-items:center;gap:14px;justify-content:center;font-size:13px}\n.cutKey span{display:inline-flex;align-items:center;gap:5px}\n.cutKey span::before{content:'';display:inline-block;width:10px;height:10px;background:#244e65;border-radius:2px}\n.cutKey span:nth-child(2)::before{background:#7593a4}.cutKey span:nth-child(3)::before{background:#3478c3}.cutKey span:nth-child(4)::before{background:#e28c24}.cutKey span:nth-child(5)::before{background:#00997e}\n.cutLegend{justify-content:flex-start;gap:7px 18px;margin:14px 0 11px;border-top:1px solid var(--line);padding-top:12px}\n.cutLegend label{display:flex;align-items:center;gap:5px;cursor:pointer}\n.cutLegend input{accent-color:var(--sea);width:16px;height:16px;margin:0}\n#sliceHint{min-height:3.4em}#sliceInfo{min-height:3em}\n.sliceMethod{color:var(--mut);font-size:13px;margin:10px 0}\n.sliceMethod summary{cursor:pointer;font-weight:600;color:var(--sea)}\n@media(max-width:825px){.cutPanel{display:flex;flex-direction:column;gap:14px}.cutMain,.cutInfo{width:100%}#sliceSide{margin:4px 0;max-height:140px}#sliceMap{height:clamp(355px,94vw,440px)}#sliceHint,#sliceInfo{min-height:0}.cutLegend{gap:10px}.cutKey{gap:10px}.cutMain{padding-top:0}.cutPanel{padding:14px}}\n.cutConfig{display:flex;flex-wrap:wrap;gap:8px 14px;align-items:center;margin-top:12px}.cutConfig .tabs button{font-size:13px;padding:4px 10px}#cutStatus[data-error]{color:#ae3227}.cutLegend label:has(:disabled){color:#6b7c83}.cutLegend input:disabled{cursor:default}\n@media(max-width:475px){#sliceTabs button{font-size:13px;padding:5px 8px}.cutConfig .tabs button{font-size:12px;padding:5px 8px}}\n\n@media(max-width:825px){\n .cutInfo{display:contents}.cutPanel{gap:9px}.cutInfo>.row,.cutPlay{width:100%}\n .cutMain{order:1}#sliceHint{order:2}.cutLegend{order:3}#sliceInfo{order:4}\n #sliceSide{margin:0;max-height:124px}.cutPlay{margin:0}\n .cutLegend{justify-content:flex-start;width:100%;margin:3px 0}\n #sliceMap{height:clamp(298px,81vw,422px)}\n}\n\n\n@media(min-width:826px){#sliceMap{height:min(400px,45vh)}} @media(max-width:475px){#sliceMap{height:min(302px,36vh)}#sliceSide{max-height:100px}.cutMain{padding-bottom:7px}.cutKey{gap:8px;font-size:12px}.cutPanel{gap:6px}}\n</style><section id=\"sectionView\">\n<div class=\"kicker\">A380 &nbsp;/&nbsp; 27472029</div>\n<div class=\"row\"><h2>游戏版横截面</h2><div id=\"sliceTabs\" class=\"tabs\"></div></div>\n<div class=\"cutConfig\"><span id=\"cutStatus\" class=\"small\"></span></div>\n<div class=\"panel cutPanel\">\n<div class=\"cutInfo\">\n<div class=\"row\"><h3 id=\"sliceTitle\">货舱楼梯</h3><output id=\"sliceX\" class=\"num\" for=\"sliceAt\"></output></div>\n<svg id=\"sliceSide\" viewBox=\"0 0 600 230\" role=\"img\" aria-label=\"机身位置与当前切面\"></svg>\n<div class=\"playback cutPlay\"><button type=\"button\" id=\"sliceBack\" aria-label=\"向机尾移动十厘米\">←</button><input id=\"sliceAt\" type=\"range\" min=\"-1020\" max=\"1020\" value=\"-886\" aria-label=\"沿机身移动截面，单位厘米\"><button type=\"button\" id=\"sliceFront\" aria-label=\"向机头移动十厘米\">→</button></div>\n<p id=\"sliceHint\"></p>\n<div class=\"cutLegend\">\n<label><input type=\"checkbox\" id=\"cutSolids\" checked>阻挡盒</label><label><input type=\"checkbox\" id=\"cutEquipment\" checked>座位与货格</label>\n<label><input type=\"checkbox\" id=\"cutCrew\" checked>实测角色位置</label><label><input type=\"checkbox\" id=\"cutOld\">对照已停用的旧架</label>\n</div>\n<div id=\"sliceInfo\" class=\"small\"></div>\n</div>\n<div class=\"cutMain\">\n<svg viewBox=\"0 0 730 914\" id=\"sliceMap\" role=\"img\" aria-label=\"从机尾朝机头看的机身横截面与碰撞盒\"></svg>\n<div class=\"cutKey\"><span>机壳</span><span>结构</span><span>楼梯</span><span>货位</span><span>角色</span></div>\n</div>\n</div>\n<details class=\"sliceMethod\"><summary>横截面数据从哪里来</summary>机壳来自模型左右各 65 个截面，按外皮三角形切开，门窗位置用连续轮廓显示。蓝灰区域来自游戏生效的机体阻挡盒，楼梯按实际斜坡碰撞绘制。浅灰座椅按包围盒绘制，橙色表示可以捆绑的位置。座位、货物、舱门和其他活动物体的碰撞形状未逐个绘制。绿色轮廓取当次路线中和切面相交的一个实际角色胶囊。旧架的红色虚线只供对照。上舱、主舱和楼梯使用游戏版固定布局。地绑区和矮架按导出结果排列。货位改变时不会叠加默认的实测角色位置。</details></section>"
const presets=[['货舱楼梯',-886],['双层矮架',-240],['前客梯',390],['检修梯',-601],['前舱门',880]]
const main=html('sliceMap'),side=html('sliceSide'),input=html('sliceAt')
const ink='#244e65',pale='#7593a4',orange='#e28c24',green='#00856f',blue='#3478c3',mut='#577383'
const u=y=>365+y, v=z=>704-z, w=x=>300+.25*x, h=z=>156-.201*z
const line=(x,y,xx,yy,c,d=2,more='')=>'<line x1="'+x+'" x2="'+xx+'" y1="'+y+'" y2="'+yy+'" stroke="'+c+'" stroke-width="'+d+'" '+more+'/>'
const label=(x,y,t,c=mut,size=20,a='middle',extra='')=>'<text x="'+x+'" y="'+y+'" font-size="'+size+'" font-weight="620" text-anchor="'+a+'" fill="'+c+'" '+extra+'>'+t+'</text>'
const rect=(x,y,ww,hh,c,extra='')=>'<rect x="'+x+'" y="'+y+'" width="'+ww+'" height="'+hh+'" fill="'+c+'" '+extra+'/>'
const poly=(points,c,extra='')=>'<polygon points="'+points.map(p=>p.map(q=>q.toFixed(2)).join(',')).join(' ')+'" fill="'+c+'" '+extra+'/>'
const lerp=(a,b,t)=>a+(b-a)*t
function profile(x){
 const j=S.shell.findIndex(row=>row[0][0]>=x),a=S.shell[j-1],b=S.shell[j]
 const t=(x-a[0][0])/(b[0][0]-a[0][0]),half=[]
 for(let i=0;i<a.length;i++){
  for(const qq of i?[a[i-1],a[i]]:[a[i]])half.push([lerp(qq[1],b[i][1],t),lerp(qq[2],b[i][2],t)])
 }
 return half.concat(half.slice().reverse().map(([y,z])=>[-y,z])).map(([y,z])=>[u(y),v(z)])
}
function slice(corners,x){
 const pts=[]
 for(let i=0;i<8;i++)for(const k of [1,2,4]){
  if(i&k)continue
  const a=corners[i],b=corners[i|k]
  if(x<Math.min(a[0],b[0]) || x>Math.max(a[0],b[0]) || Math.abs(b[0]-a[0])<.0001)continue
  const t=(x-a[0])/(b[0]-a[0])
  pts.push([u(lerp(a[1],b[1],t)),v(lerp(a[2],b[2],t))])
 }
 if(pts.length<3)return null
 const mx=pts.reduce((s,t)=>s+t[0],0)/pts.length,my=pts.reduce((s,t)=>s+t[1],0)/pts.length
 return pts.sort((a,b)=>Math.atan2(a[1]-my,a[0]-mx)-Math.atan2(b[1]-my,b[0]-mx))
}
const original=S.boxes.slice(),shelves=original.filter(([k])=>k==='shelf').sort((a,b)=>a[1][0][0]-b[1][0][0])
const note=html('cutStatus')
let plan=S.plans[0],base=true,crewWanted=true,focus=null
const capacity=t=>2*t.cols+4*t.bays.length
function parseLayout(t){
 if(!t||typeof t!=='object'||Array.isArray(t)||t.format!=='cabinlab.cargo.1'||t.build!==27472029
   ||Object.keys(t).sort().join(',')!=='bays,build,cols,format,x')throw Error('请选择设计器的游戏货舱配置。')
 const {cols,x,bays}=t
 if(!Number.isInteger(cols)||!Number.isInteger(x)||cols<2||cols>22||x-44*cols< -996||x+44*cols>1048)throw Error('地绑区的列数或位置越界。')
 if(!Array.isArray(bays)||bays.length>4||bays.some((k,i)=>!Number.isInteger(k)||k< -492||k>934||(i>0&&k-bays[i-1]<168)))throw Error('请检查矮货架数量、位置和间距。')
 return {format:t.format,build:t.build,cols,x,bays}
}
function selectLayout(t){
 t=parseLayout(t)
 const {cols,x,bays}=t
 const missing=!bays.length
 const nextBoxes=original.filter(([k])=>k!=='shelf')
 for(const [id,c] of bays.entries())nextBoxes.push(['shelf',shelves[id][1].map(([xx,y,z])=>[xx+c-S.plans[0].bays[id],y,z])])
 if(base)crewWanted=html('cutCrew').checked
 S.boxes=nextBoxes;plan=t
 base=JSON.stringify(t)===JSON.stringify(S.plans[0])
 html('cutCrew').disabled=!base;html('cutCrew').checked=base&&crewWanted
 presets[1][0]=missing?'地绑区':'双层矮架';presets[1][1]=missing?x:bays[0]
 html('sliceTabs').children[1].textContent=presets[1][0]
 delete note.dataset.error
 note.textContent=capacity(t)+' 格 · 双排 '+cols+' 列 · '+bays.length+' 组矮架 · '+(base?'默认布局，含角色实测点':'布局预览，已隐藏默认角色路线')
 focus=base?0:1;draw(presets[focus][1],focus)
}
const ranges=[[-990,-760,0],[64,792,2],[-798,-435,3],[800,920,4]]
function draw(x,preferred=-1){
 x=Math.max(-1020,Math.min(1020,Math.round(x)))
 input.value=x;html('sliceX').textContent='X '+(x>0?'+':'')+x+' cm'
 const matches=ranges.filter(([l,r])=>x>=l&&x<=r)
 let which=matches.length?matches[0][2]:-1
 const rack=plan.bays.findIndex(k=>Math.abs(x-k)<=83.9)
 if(rack>=0&&which===-1)which=1
 if(preferred>=0)which=preferred
 focus=which
 ;[...html('sliceTabs').children].forEach((b,i)=>b.setAttribute('aria-pressed',i===which))
 const start=plan.x-44*plan.cols
 const col=x>=start&&x<=(start+88*plan.cols)?Math.min(plan.cols,Math.floor((x-start)/88)+1):0
 const name=rack<0?'无矮货架':'ABCD'[rack]+' 架'
 const info=['下舱楼梯横穿主舱地板开口。左侧蓝色是实际行走的斜面，楼梯宽 178 厘米。可勾选旧架对照原有位置。','底舱左边是两层矮架，每层净高 71.4 厘米。右边是连续两排地绑区。中央过道净高约 151 厘米，站在过道上按 F5 装卸。','左边蓝色斜面通往上层。上方挡板顺着机身收拢，平台从前舱楼梯转进上舱过道。','检修梯从上舱后方升到机顶。带上工具柜里的锤子，登上步道后朝机头方向走。','从舱门进来后沿过道走向机尾，绕过下舱护栏再回身。前客梯和货舱楼梯在不同位置。']
 if(!plan.bays.length)info[1]='本配置没有矮货架。内排靠近过道，外排靠近机壁，四格大件要占相邻两整列。'
 else info[1]='左侧矮货架每组两层，每层两格，净高 71.4 厘米。'+(col?'当前截面右侧是连续地绑区。':'当前截面没有地绑位。')+'中央过道净高约 151 厘米。'
 html('sliceTitle').textContent=which>=0?presets[which][0]:'舱内横截面'
 html('sliceHint').textContent=(info[which]||'朝机头看，图中左边为左舷，右边为右舷。把切面移到蓝色的楼梯上，可以看到相连的两层。')
 const hull=profile(x)
 let art=poly(hull,'#fff','stroke="'+ink+'" stroke-width="5" stroke-linejoin="round" data-role="hull"')
 const paleLine='stroke-dasharray="8 7"'
 for(const z of [-155,0,325,571])art+=line(28,v(z),702,v(z),'#b5cbd1',1.4,paleLine)
 let solids=0,disabled=0
 const showBoxes=html('cutSolids').checked,showEquip=html('cutEquipment').checked
 for(const [role,corners] of S.boxes){
  const pts=slice(corners,x)
  if(!pts)continue
  solids++
  if(role==='shelf'&&showEquip){
   art+=poly(pts,'#fff0d0','stroke="'+orange+'" stroke-width="3" data-role="low-rack"')
   for(const [top,t] of [[-151,4],[-78,1.6],[-5,1.6]])art+=rect(u(-210),v(top),80,t,orange,'data-role="rack-board"')
   art+=label(u(-170),v(-52),name,'#934209',21)
  }else if(showBoxes){
   const ramp=['cargo_stair','boarding_stair','roof_stair'].includes(role)
   art+=poly(pts,ramp?blue:pale,'stroke="'+(ramp?'#144a85':'#4f7587')+'" stroke-width="1.6" data-role="'+role+'"')
  }
 }
 if(showEquip){
  for(const [cx,y,z,dx,dy,dz] of S.chairs)if(Math.abs(x-cx)<=dx)art+=rect(u(y-dy),v(z+dz),dy*2,dz*2,'#dfe7e9','rx="9" stroke="#90a6b1" stroke-width="2.4" stroke-dasharray="7 4"')
  if(col)for(const [i,y] of [89,169].entries()){
   art+=rect(u(y-38),v(-146),76,9,orange,'rx="2" data-role="floor-slot"')
   art+=label(u(y),v(-132),String(col).padStart(2,'0')+(i?'外':'内'),'#99540c',21)
  }
 }
 if(html('cutOld').checked)for(const [cx,y,z,dx,dy,dz]of S.old)if(Math.abs(x-cx)<=dx){
  disabled++
  art+=rect(u(y-dy),v(z+dz),2*dy,2*dz,'#f3746618','rx="5" stroke="#c4423b" stroke-dasharray="10 6" stroke-width="3" data-role="old-rack"')
  art+=label(u(y),v(z)+9,'旧架','#bd3630',24)
 }
 const route=which===3||which===-1&&x> -435&&x< -346?2:which===2||which===4||x>0?1:0
 const pick=S.paths[route].reduce((a,b)=>Math.abs(b[0]-x)<Math.abs(a[0]-x)?b:a)
 const [radius,half]=S.capsule
 const rr=radius*radius-(pick[0]-x)**2
 let player=''
 if(html('cutCrew').checked&&rr>.25){
  const r=Math.sqrt(rr),shaft=half-radius
  art+=rect(u(pick[1]-r),v(pick[2]+shaft+r),2*r,2*(shaft+r),'#9fe7cb','rx="'+r+'" stroke="'+green+'" stroke-width="3" data-role="crew"')
  player=['搬运钢琴','走向上舱','登机顶'][route]+'实测点，角色中心相对主舱地板 '+Math.round(pick[2])+' 厘米。'
 }
 for(const [z,t] of [[414,'上舱'],[112,'主舱'],[-86,'货舱']]){
  if(z===414&&(x<-937||x>851))continue
  const near=player&&Math.abs(pick[2]-z)<100&&Math.abs(pick[1]-(z===-86&&x>=-990&&x<=-728?43:0))<54
  if(!near&&!(which===3&&z===414))art+=label(365+(z===-86&&x>=-990&&x<=-728?43:0),v(z),t,'#5a7380',24)
 }
 art+=label(36,46,'左舷',ink,24,'start')+label(694,46,'右舷',ink,24,'end')+label(365,901,'机尾朝向机头',mut,22)
 for(const [a,b] of [[37,137],[37,37],[137,137]])art+=line(a,a===b?884:890,b,a===b?896:890,mut,2.5)
 art+=label(87,878,'1 m',mut,19)
 main.innerHTML=art
 const current='本截面有 '+solids+' 个生效的机体阻挡盒。'+(col?'地绑 '+String(col).padStart(2,'0')+' 列，':'无地绑位，')+name+'。'
 html('sliceInfo').textContent=current+(html('cutOld').checked?(disabled?'红虚线处原架已隐藏，碰撞已关闭。':'当前位置不经过旧货架。'):'')+player
 main.setAttribute('aria-label',html('sliceTitle').textContent+'，'+current+player)
 const edge=S.shell.map(row=>[w(row[0][0]),h(row.at(-1)[2])]).concat(S.shell.slice().reverse().map(row=>[w(row[0][0]),h(row[0][2])]))
 let strip=poly(edge,'#e7f0f2','stroke="'+ink+'" stroke-width="2"')
 for(const [a,b,z]of [[-1022,1062,-155],[-1150,1100,0],[-943,857,325],[-435,1006,571]])strip+=line(w(a),h(z),w(b),h(z),'#638295',2)
 for(const [a,z,b,t]of [[-990,0,-760,-155],[792,0,64,325],[-798,325,-435,571]])strip+=line(w(a),h(z),w(b),h(t),blue,6)
 for(const [t,z]of [['上舱',407],['主舱',123],['货舱',-112]])strip+=label(278,h(z),t,ink,17)
 for(const p of plan.bays)strip+=rect(w(p-84),h(-6),42,25,'#efbb6b','stroke="#bd7827" stroke-width="1" rx="2" data-rack="preview"')
 for(let j=0;j<plan.cols;j++)strip+=rect(w(start+j*88)+.5,h(-130),21,4,'#c16f1a','data-pair="pad"')
 strip+=line(w(x),12,w(x),199,green,3)+'<circle cx="'+w(x)+'" cy="12" r="6" fill="'+green+'"/>'
 strip+=label(16,222,'机尾',mut,17,'start')+label(580,222,'机头',mut,17,'end')+label(300,222,'沿机身移动切面',green,16)
 side.innerHTML=strip
}
buttons('sliceTabs',presets.map(p=>p[0]),0,i=>draw(presets[i][1],i))
input.oninput=()=>draw(Number(input.value))
html('sliceBack').onclick=()=>draw(Number(input.value)-10)
html('sliceFront').onclick=()=>draw(Number(input.value)+10)
for(const id of ['cutSolids','cutEquipment','cutCrew','cutOld'])html(id).onchange=()=>draw(Number(input.value),focus)
function point(e){const at=new DOMPoint(e.clientX,e.clientY).matrixTransform(side.getScreenCTM().inverse());draw((at.x-300)*4)}
side.onpointerdown=e=>{side.setPointerCapture(e.pointerId);point(e)}
side.onpointermove=e=>{if(side.hasPointerCapture(e.pointerId))point(e)}
side.style.touchAction='pan-y'

selectLayout(config)
}
