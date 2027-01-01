"""Assemble the offline player from the currently selected saved draft."""
from pathlib import Path
from tempfile import TemporaryDirectory
import argparse,sys,json,subprocess,os
import snapshots as snap

root=Path(__file__).resolve().parents[1]
before=('common','labspawn')
after=('fit','attach','interaction','hold','systems','overhead','routing','manifest',
       'operations','instruments','boarding','uld','trailer','cases','cabinOps','flight','deck','live')
def select(versions,rate):
 import tkinter as tk
 from tkinter import ttk
 win=tk.Tk()
 win.title('A380  ·  选择项目快照')
 win.resizable(True,False)
 win.minsize(620,240)
 win.configure(bg='#eff4f6')
 style=ttk.Style(win)
 style.configure('Treeview',font=('Microsoft YaHei UI',10),rowheight=34)
 top=tk.Frame(win,bg='#eff4f6');top.pack(fill=tk.X,padx=24,pady=(19,11))
 tk.Label(top,text='选择本次飞行的布局',bg='#eff4f6',fg='#183c50',font=('Microsoft YaHei UI',15,'bold')).pack(anchor=tk.W)
 tk.Label(top,text='座位数取自快照内容。默认加载 02.json。',bg='#eff4f6',fg='#3b6173',font=('Microsoft YaHei UI',10)).pack(anchor=tk.W,pady=(5,0))
 keys=('title','stamp','main','top','total')
 rows=ttk.Treeview(win,columns=keys,show='headings',selectmode='browse',height=max(3,min(9,len(versions))))
 for k,t,w in zip(keys,('快照','版本标记','主舱','上舱','合计'),(262,123,62,62,62)):
  rows.heading(k,text=t)
  rows.column(k,width=w,anchor='w' if k=='title' else 'center',stretch=k=='title')
 for j,s in enumerate(versions):
  count=[sum(o['type']=='seat' and o['deck']==d for o in s['model']['parts']) for d in (0,1)]
  rows.insert('',tk.END,iid=str(j),values=(s['title'],s['stamp'],*count,sum(count)))
 rows.pack(padx=24,fill=tk.BOTH,expand=True)
 rows.selection_set('0');rows.focus('0');rows.focus_set()
 chosen=[]
 def ok(e=None):
  if rows.selection():
   chosen.append((versions[int(rows.selection()[0])],int(scale.get()[0])));win.destroy()
 bottom=tk.Frame(win,bg='#eff4f6');bottom.pack(fill=tk.X,pady=18,padx=24)
 tk.Label(bottom,text='原版候机人数',bg='#eff4f6',fg='#183c50',font=('Microsoft YaHei UI',10)).pack(side=tk.LEFT)
 scale=ttk.Combobox(bottom,values=('1×','2×','3×'),state='readonly',width=5)
 scale.current(rate-1);scale.pack(side=tk.LEFT,padx=8)
 tk.Button(bottom,text='启动离线副本',command=ok,bg='#116864',fg='white',activebackground='#1f877f',activeforeground='white',font=('Microsoft YaHei UI',10,'bold'),bd=0,padx=18,pady=7).pack(side=tk.RIGHT)
 ttk.Button(bottom,text='取消',command=win.destroy).pack(side=tk.RIGHT,padx=12)
 win.bind('<Return>',ok);rows.bind('<Double-Button-1>',ok);win.bind('<Escape>',lambda e:win.destroy())
 win.update_idletasks()
 win.geometry('+{}+{}'.format(max(0,(win.winfo_screenwidth()-win.winfo_width())//2),max(0,(win.winfo_screenheight()-win.winfo_height())//2)))
 win.lift()
 win.mainloop()
 return chosen[0] if chosen else None

def build(s,dest,rate=None,*,crew_dir=None,awake=False):
 if awake and (crew_dir is None or rate is None):
  raise ValueError('裂壳需要同版本的独立机组包')
 key=snap.sig(s)
 print('本次使用',snap.label(s),key,flush=True)
 with TemporaryDirectory(prefix='CabinLab-build-') as tmp:
  f=Path(tmp)/'player'
  bundle=Path(tmp)/'studio.cjs'
  subprocess.run(['node',root/'bridge'/'compile.cjs',bundle],cwd=root,check=True)
  data=json.dumps({'model':s['model'],'sig':key},ensure_ascii=False).encode('utf8')
  child=subprocess.run(['node',bundle,f],cwd=root,input=data,stderr=subprocess.PIPE)
  if child.returncode:
   text=child.stderr.decode('utf8','replace')
   raise ValueError(next((l[7:] for l in text.splitlines() if l.startswith('Error: ')),text[-650:]))
  a=json.loads(f.with_suffix('.audit').read_text('utf8'))
  p=a['plan']
  if p['signature']!=key or len(p['seats'])!=sum(p['counts'][:2]):
   raise ValueError('生成结果与快照的座位数或版本不符')
  def read(name):
   return (root/'src'/(name+'.lua')).read_text('utf-8-sig')
  init=[read(n) for n in before]
  if rate is not None:
   from passengers import compile_gate
   if crew_dir is not None:
    init.append(compile_gate(p,rate,crew_dir,crew=True,awake=awake))
   else:
    init.append(compile_gate(p,rate,root/'native')+'installGate()')
   print(f'原版候机人数 {rate}×，座位 {len(p["seats"])}',flush=True)
  else:
   # This file can be inspected on platforms without MSVC or the game.
   # If someone loads it as a mod, do not build a partial aircraft.
   init.insert(0,"do print('[A38] GATE_LOAD_FAILED preview only. Start CabinLab using the offline launcher.');return end")
  modules=after if crew_dir is None else after[:-1]+('multiplayer',)
  if awake:
   from planet_skin import bake
   init.append(bake())
   modules=modules[:-1]+('awake','awakeEco','awakeMesh','awakeCreature','awakeSurface','awakeFlight','multiplayer')
  code='\n'.join(init+[f.with_suffix('.lua').read_text('utf8')]+[read(n) for n in modules])
  with Path(dest).open('xb') as out:out.write(code.encode('utf8'))
  print('已生成机身、楼板、楼梯及交互点。',flush=True)
def main():
 parser=argparse.ArgumentParser()
 parser.add_argument('--dest',type=Path)
 parser.add_argument('--pick',action='store_true')
 parser.add_argument('--list',action='store_true')
 parser.add_argument('--version')
 parser.add_argument('--offline-gate',type=int,choices=(1,2,3))
 args=parser.parse_args()
 versions=snap.saved()
 if not versions:raise ValueError('请将设计器导出的方案放在 layouts 目录。')
 if args.list:
  for s in versions:print(snap.sig(s),snap.label(s))
  return 0
 if not args.dest:parser.error('--dest required')
 if args.version:
  model=next((s for s in versions if args.version in (s["id"],snap.sig(s))),None)
  if not model:raise ValueError('所选快照已不存在，未启动。')
 elif args.pick:
  picked=select(versions,args.offline_gate or 3)
  if picked is None:return 7
  model,rate=picked
  if args.offline_gate:args.offline_gate=rate
 else:model=versions[0]
 build(model,args.dest,args.offline_gate)
 return 0
if __name__=='__main__':
 try:sys.exit(main())
 except Exception as err:
  print('快照版未启动。',str(err),file=sys.stderr)
  sys.exit(1)
