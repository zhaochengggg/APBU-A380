"""Project layouts only. Each file can be imported into the web editor."""
from pathlib import Path
import hashlib,json
def saved():
 folder=Path(__file__).resolve().parents[3]/'layouts'
 result=[]
 for path in sorted(folder.glob('*.json'),key=lambda p:(p.name!='02.json',p.name)):
  m=json.loads(path.read_text('utf-8-sig'))
  m=m.get('design',m)
  if m.get('format')!='cabinlab.1' or not isinstance(m.get('parts'),list):
   raise ValueError(f'Invalid CabinLab layout: {path.name}')
  v=dict(id=path.stem,title=path.stem+' · '+m['name'],model=m)
  v['stamp']=sig(v)
  result.append(v)
 return result
def sig(s):return hashlib.sha256(json.dumps(s['model'],sort_keys=True,ensure_ascii=False).encode()).hexdigest()[:12]
def label(s):
 seats=[sum(p['type']=='seat' and p['deck']==d for p in s['model']['parts']) for d in (0,1)]
 return '{}  |  {}  |  主舱 {} 座 · 上舱 {} 座'.format(s['title'],s['stamp'],*seats)
if __name__=='__main__':
 sys.stdout.reconfigure(encoding='utf-8')
 for s in saved():print(s['id'],sig(s),label(s))
