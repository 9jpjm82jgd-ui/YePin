from pathlib import Path
import math,json,Pinyin2Hanzi
root=Path(Pinyin2Hanzi.__file__).parent/'data'
def read(k):return json.loads((root/(k+'.json')).read_text(encoding='utf8'))
def pack(o):return json.dumps(o,ensure_ascii=False,separators=(',',':'))
def enrich(path):
 base,other=path.read_text(encoding='utf8')[8:].split(';var extra=',1)
 tail,tag=other.split(';var labels=')
 labels=json.loads(tag.rstrip(';'))
 rows=json.loads(base)
 index={(r[0],r[1]):r for r in rows}
 syllables=set(y for r in rows for y in r[3].split())
 for k,items in read('dag_phrase').items():
  parts=k.split(',')
  if not 2<=len(parts)<=6 or not all(y in syllables for y in parts):continue
  for w,f in items:
   if f<.20045 or len(w)!=len(parts) or not all('一'<=c<='鿿' for c in w):continue
   code=''.join(parts)
   weight=max(45,min(9000,round((f-.2)*150000)))
   row=index.setdefault((code,w),[code,w,weight,' '.join(parts)])
   row[2]=max(row[2],weight)
 for w,parts in [('里脊','li ji'),('里脊肉','li ji rou'),('猪里脊','zhu li ji'),('牛里脊','niu li ji'),('鸡柳','ji liu'),('肉段','rou duan'),('肉丸','rou wan'),('带骨肉','dai gu rou'),('鱼块','yu kuai'),('藕条','ou tiao')]:
  key=parts.replace(' ','')
  index[key,w]=[key,w,1800,parts]
  labels[w]='food'
 rows=sorted(index.values())
 # Auxiliary index for low-count phrases. It is only read for complete spellings.
 rare={}
 for k,items in read('dag_phrase').items():
  parts=k.split(',')
  if not 3<=len(parts)<=5 or not all(y in syllables for y in parts):continue
  code=''.join(parts)
  for w,f in items:
   if (code,w) in index or len(w)!=len(parts) or not all('一'<=c<='鿿' for c in w):continue
   rare.setdefault(code,[]).append([w,''.join(str(len(y)) for y in parts)])
 print('additional',sum(map(len,rare.values())))
 # Pack low-frequency rows by prefix to avoid thousands of JS arrays at startup.
 import collections
 compact=collections.defaultdict(str)
 for key,batch in rare.items():
  compact[key[:4]]+='|'+key+':'+','.join(word+widths for word,widths in batch)
 rare=compact
 # Keep common transitions compact, scaled to quarter log units.
 pairs={}
 for c,h in read('hmm_transition')['data'].items():
  if len(c)!=1:continue
  cells=[(w,min(15,round(2.1*math.log1p(v*1300)))) for w,v in h.items() if len(w)==1 and v>=.0003]
  if cells:pairs[c]=[''.join(w for w,_ in cells),''.join(format(n,'x') for _,n in cells)]
 path.write_text('var lex='+pack(rows)+';var extra='+tail+';var labels='+pack(labels)+';var links='+pack(pairs)+';var rare='+pack(rare)+';',encoding='utf8')
 print(len(rows),sum(len(v[0]) for v in pairs.values()))
