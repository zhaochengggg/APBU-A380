// Findings for a specific, separately tested demo build. No native endpoints in this page.
import {totals} from './freight.js'
import {gameHoldPanel} from './hold-game.js'
export const checkedBuild='27472029'
// Name, finding from the demo / separate 20-seat test, behavior of the editor.
export const gameplay={
 rack:['旧行李架','后舱只有同款矮货架和地轨。旧 Mod 另有座位上方的小包处理。','快照版跳过旧架，按座位生成随身包格。'],
 bench:['休息长椅','未找到对应的独立乘客座位或休息交互。','只占空间，不计入乘客座位。'],
 cargo:['占位箱','货物是有种类、持有者和绑定位的游戏物品。','仅供网页试摆，游戏从当局合同生成货物。'],
 hatch:['检修口','原机有外梯和天线。快照版实测持锤升到机顶、修好天线后返回。','上舱黄色检修板按 F9 升降，靠近天线按 F9 检修。'],
 shelf:['矮货架','原版两架共 8 格。货舱版四架共 16 格，净高 71.4 厘米。沙滩球、足球能上架，救生圈要地绑。','每架双层四格，按快照布置。试装物品不会带入合同。'],
 tie:['地绑位','两排各 3 格。保险箱和桶占 1 格，自行车占 2 格，钢琴占 4 格。','按快照生成双排地绑位。F4 旋转双格货，F5 装卸。'],
 stair:['楼梯','货舱版可手持货物沿机尾楼梯走进底舱。上楼和机顶用另外两段楼梯。','快照版照梯位开楼板，角色可以直接步行上下。'],
 seat:['乘客座椅','原机 10 座。货舱版已实测两层各 10 人从登机到落地。','快照版按座位安排候补，02 已实测两层各 18 人送达。'],
 door:['舱门','主舱门、应急出口和尾部跳板独立。货舱版实测前门、尾门能开关。','按舱壁开孔并安装门扇。地面靠近前门、尾门和货舱门按 F9。'],
 wc:['洗手间','能开关洗手间门，货舱版实测角色能进出。未测马桶独立交互。','快照版把示意块接到舱壁，保留可开关的门和内部空间。'],
 galley:['厨房','能煮咖啡、取杯、从冰箱取冷餐，用微波炉加热并取出热餐。','快照版把冰箱、咖啡机和微波炉安在厨房位置。'],
 tools:['工具柜','原机 11 个物品挂位，实测能从 2 号挂位取下锤子。','快照版把原机工具挂到柜内。'],
 cart:['餐车','原机能抓住餐车并使其移动。停靠点是另一个部件。','使用原机餐车，停靠点在前舱。'],
 wall:['隔断','结构件通过碰撞影响通行，无需独立的操作按钮。','快照版依照隔断位置设置碰撞。']
}
export function auditDesign(m){
 const byType=Object.fromEntries(Object.keys(gameplay).map(k=>[k,0]))
 const seats=[0,0]
 let wideShelf=0
 for(const o of m.parts){
  byType[o.type]++
  if(o.type==='seat'&&o.deck<2)seats[o.deck]++
  if(o.type==='shelf')wideShelf+=o.loads.filter(v=>v.n>1).length
 }
 const slots=totals(m,null)
 return {byType,seats,slots,wideShelf}
}
// Never target a renamed, moved, resized, rotated or locked item, or an ambiguous duplicate.
export function standardRacks(m){
 const matches=m.parts.filter(o=>o.type==='rack'&&o.deck===0&&o.x===-855&&Math.abs(o.y)===127&&
  o.name===(o.y<0?'左':'右')+'侧行李架'&&o.l===202&&o.w===92&&o.h===125&&o.a===0&&o.sub===0&&o.side===Math.sign(o.y))
 return matches.filter(o=>!o.locked&&matches.filter(p=>p.y===o.y).length===1)
}
export const inLibrary=k=>!['rack','bench'].includes(k)
export function designNote(o){
 if(o.type==='stair'&&o.deck===2)return '快照版沿梯走到底舱，大件也可从右后货舱门装入。'
 return gameplay[o.type][2]
}


export function auditView(m,canEdit){
 const {byType:n,slots:f,seats,wideShelf}=auditDesign(m)
 const originals=standardRacks(m)
 const dataRows=Object.entries(gameplay).sort(([a],[b])=>Number(!n[a])-Number(!n[b])).map(([k,[name,native,page]])=>
  '<div class="playRow'+(!n[k]?' absent':'')+'" data-kind="'+k+'"><b>'+name+'<small>'+(n[k]?n[k]+' 个':'未放置')+'</small></b><span>'+native+'</span><span>'+page+'</span></div>')
 const sides=originals.length===2?'左右两侧':originals[0]?.y<0?'左侧':'右侧'
 const action=canEdit&&originals.length?
   '<button class="btn compact" data-do="clearLegacyRacks">移除'+sides+'默认架 · 可撤销</button>':''
 const legacy=n.rack?'<div class="rackFinding"><div><b>旧稿中有 '+n.rack+' 个无功能行李架</b><small>会挡路，不能收包。移除默认架不会移动楼梯或矮货架。</small></div>'+action+'</div>':''
 return '<div class="gameAudit">'+
  '<div class="playLead"><b>当前草稿未自动载入游戏</b><span>离线试玩版 · Build '+checkedBuild+'</span></div>'+
  '<div class="auditGrid">'+
    '<div><small>原版试玩</small><b>10 座 · 14 格</b><span>8 架位 + 6 地绑位</span></div>'+
    '<div><small>A380 货舱版</small><b>10 + 10 座 · 60 格</b><span>默认 16 架位 + 44 地绑位</span></div>'+
    '<div><small>本页草稿</small><b>'+seats.join(' + ')+' 座 · '+f.count+' 格</b><span>'+f.shelf+' 架位 + '+f.floor+' 地绑位</span></div>'+
  '</div>'+legacy+'<div class="playNotes"><b>快照版 · 整机布局</b><p>在方案管理里另存快照，双击 A380-Snapshot.cmd 载入最新版本，A380-Choose.cmd 可选择旧版。下方导出区只供旧的 20 座货舱版使用。</p></div>'+gameHoldPanel(m,canEdit)+
  '<p>快照版按机身尺寸、楼层、楼梯、座椅和货位生成游戏布局。试装货物和占位箱仅用于设计。</p>'+
  (wideShelf?'<p class="untestedLoad">这份草稿有 '+wideShelf+' 件双格货放在架上。已保留原位置。双格货需要地绑，可取下后改放地面。</p>':'')+
  '<div class="playRow playHeader"><b>部件</b><b>游戏实测与版本说明</b><b>快照版中的用途</b></div>'+dataRows.join('')+
  '<div class="playNotes"><b>货舱版已在独立副本实测</b><p>一趟 20 人航班中，4 件合同货和 3 件托运行李从底舱交付，两个货单均有收入。默认布局另测过 11 架钢琴和 16 件矮货同时装满。空手按 F5 可从任一占用格取回整件。</p><b>装货查漏</b><p>登机时按 F8 看场内已绑货物和托运行李的件数，4 秒内再按一次查漏。「某人的假期」共 5 件，自行车和救生圈放地上，两个沙滩球和一个足球能上架。</p><b>本页的限制</b><p>空间检查只查网页布局。登机、乘客需求、尾部跳板、补给、保险丝盒、机顶维修和合同结算均在游戏里处理。</p>'+
  '<b>低顶跳跃</b><p>网页按头顶余量限制跳跃。游戏版由原生角色与实体楼板碰撞决定跳高，未改角色跳跃参数。</p></div></div>'
}

