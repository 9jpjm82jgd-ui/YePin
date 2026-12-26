import json
from pathlib import Path
d=json.load(open('scores.json',encoding='utf8'))
names={'0':'原版','1':'雾凇','2':'THUOCL','3':'双词库','7':'双词库和三元模型'}
lines=['# 叶拼 1.0.7 离线对照测试','','五组使用同一份原始引擎和词库。原版关闭三个新增模块，保留 1.0.6 内置的相邻字统计及搭配规则。测试只使用全拼，无用户记忆。旧样本 60 条，另选 40 条口语、地名、饮食及技术词。精确匹配目标汉字，包括异体和同义写法的差异。这不是随机抽样，不能用来推断个人真实打字速度。','','|增量配置|旧组首选 /60|新组首选 /40|总首选 /100|总前五 /100|','|---|---:|---:|---:|---:|']
for key,name in names.items():
 rows=d[key]
 n=[sum(w==a[0] for w,s,a in batch) for batch in rows]
 lines.append('|'+name+'|'+'|'.join(map(str,n+[sum(n),sum(w in a for batch in rows for w,s,a in batch)]))+'|')
lines+=['','首选仍错的输入均可在前五找到。西湖醋鱼单独验收，未计入这 100 条。','','|目标|全拼|'+'|'.join(names.values())+'|','|---|---|---|---|---|---|---|']
for j,batch in enumerate(d['0']):
 for i,(w,s,a) in enumerate(batch):
  lines.append('|'+w+'|'+s+'|'+'|'.join(d[k][j][i][2][0] for k in names)+'|')
Path('Results.md').write_text('\n'.join(lines),encoding='utf8')
