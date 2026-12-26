import gzip
from pathlib import Path
from collections import Counter,defaultdict
from pypinyin import lazy_pinyin
import math,json,re
root=Path('Sources')
def js(x):return json.dumps(x,ensure_ascii=False,separators=(',',':'))
def read(t):
 data = gzip.decompress((root/(t+'.gz')).read_bytes()) if t == 'base.dict.yaml' else (root/t).read_bytes()
 for l in data.decode('utf-8-sig').splitlines():
  a=l.strip().split('\t')
  if len(a)>=2 and a[-1].strip().isdigit() and re.fullmatch('[一-鿿]{2,9}',a[0].strip()):yield a[0].strip(),a[1].strip().split(),int(a[-1])
ice={};domain={};ng=Counter();prev=Counter()
def train(w,n):
 if len(w)<3:return
 v=min(150,math.sqrt(n+2))
 for i in range(len(w)-2):
  tri=w[i:i+3];ng[tri]+=v;prev[tri[:2]]+=v
def put(dic,w,parts,score):
 if len(w)!=len(parts) or not all(re.fullmatch('[a-z]{1,6}',p) for p in parts):return
 code=''.join(parts)
 k=(code,w)
 dic[k]=(max(score,dic.get(k,(-100,))[0]),''.join(str(len(p)) for p in parts),''.join(p[0] for p in parts))
for w,p,f in read('base.dict.yaml'):
 train(w,f)
 if (len(w)==2 and f>=3300) or (len(w)>2 and f>=700):
  put(ice,w,p,min(-7,-15+math.log(1+f/90))-max(0,len(w)-3)*.45)
for w,p,f in read('ext.dict.yaml'):
 train(w,f)
for name,limit in [('food',0),('IT',30),('diming',400)]:
 for w,_,f in read('THUOCL_'+name+'.txt'):
  if f>=limit:put(domain,w,lazy_pinyin(w),min(-7.7,-13+math.log1p(f/350))-(1 if len(w)==2 else 0))
def pack(d,short=False):
 m=defaultdict(list)
 for (code,w),(s,parts,abbr) in d.items():
  if short:
   if len(w)<3:continue
   code=abbr
  m[code].append((s,w,parts))
 blocks=defaultdict(str)
 for code,v in sorted(m.items()):
  blocks[code[:4]]+='|'+code+':'+','.join('%02x'%round(-10*s)+w+parts for s,w,parts in sorted(v,reverse=True)[:(5 if short else 10)])
 return blocks
b=defaultdict(str)
for t,f in ng.most_common(90000):
 q=round(4*math.log(1+f/(prev[t[:2]]+150)*18))
 if q>=2:b[t[:2]]+=t[2]+format(min(q,15),'x')
print(len(ice),len(domain),sum(len(x)//2 for x in b.values()))
Path('addon.js').write_text('var packs='+js([pack(ice),pack(domain),pack(domain,True)])+';var triples='+js(b)+';',encoding='utf8')
