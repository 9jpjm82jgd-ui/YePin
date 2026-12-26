"""Regenerate with jieba 0.42.1 and pypinyin 0.56.0."""
import jieba,re,json
from pathlib import Path
from pypinyin import lazy_pinyin
words={}
for line in Path(jieba.__file__).with_name('dict.txt').read_text(encoding='utf8').splitlines():
 w,n,*_=line.split()
 if re.fullmatch('[一-龥]{1,7}',w):words[w]=words.get(w,0)+int(n)
entries={}
for w,n in sorted(words.items(),key=lambda x:-x[1]):
 if len(w)>1 and len(entries)>46000 and n<85:continue
 p=''.join(lazy_pinyin(w))
 if p.isascii() and p.isalpha():entries[p,w]=n
for item in """nihao你好 nihai你还 nihan你喊 nimenhao你们好 nihaoshijie你好世界 woshi我是 woshige我是个 lezi乐子 woxiang我想 woai我爱 woaini我爱你 wohai我还 zai在 zaijian再见 zaima在吗 zaiganma在干嘛 zaoshanghao早上好 wanan晚安 meishi没事 meiyou没有 keyi可以 xiexie谢谢 bukeqi不客气 duibuqi对不起 haode好的 xihuan喜欢 shanghai上海 jiading嘉定 huanying欢迎 zhongguo中国 shurufa输入法 pinyin拼音 jianpan键盘 zuhe组合 zuhejian组合键 ceshi测试 pin拼 yin音 hanzi汉字 zhongwen中文 shenme什么 zhege这个 weishenme为什么 wojuede我觉得 jintian今天 tianqi天气 bucuo不错 shouji手机 zhende真的 haoba好吧 hahaha哈哈哈 lve略 nv女 ne呢 ma吗 le了 de的 shi是 ni你 wo我 hao好 ta他""".split():
 p,w=re.match('([a-z]+)(.+)',item).groups()
 entries[p,w]=max(entries.get((p,w),0),{'你还':10000,'你喊':200,'你好':320000}.get(w,160000))
# Keep real syllable boundaries, including polyphonic word readings.
for item in """刚刚 哥哥 广告 国光 乖乖 改革 工作 国家 公共 赶快 干嘛 干什么 晚上好 没关系 明天 好的 你好 你好吗 你们 我们 一起 朋友 时候 今天 天气 怎么 怎么样 现在 什么 谢谢 知道 学习 生活 已经 再见 哈哈 我喜欢 电影院 计算机 手机 输入法 自适应 键盘 不知道 没有 对不起 程序员""".split():
 key=(''.join(lazy_pinyin(item)),item)
 entries[key]=max(28000,entries.get(key,0))
for w,n in [('大家好',100000),('我喜欢你',160000),('试试',82000),('谢谢',165000),('哈哈哈',130000),('好好',90000),('上海',165000),('生活',100000),('中国人',130000),('手机',99000),('刚刚',145000),('哥哥',110000),('广告',75000),('哈哈',210000),('你好吗',170000),('我们',185000),('知道',120000),('中国',200000)]:
 entries[''.join(lazy_pinyin(w)),w]=n
rows=[]
for (p,w),n in entries.items():
 parts=lazy_pinyin(w)
 if ''.join(parts)!=p:
  if len(w)==1:parts=[p]
  else:
   print('override',p,w,parts)
   parts={'这个':['zhe','ge'],'我是个':['wo','shi','ge'],'乐子':['le','zi'],'没事':['mei','shi'],'你还':['ni','hai'],'我还':['wo','hai']}.get(w,parts)
 assert ''.join(parts)==p,(w,p,parts)
 # Distinguish multiword conversational phrases from single dictionary terms.
 cuts={'你好世界':[2],'我喜欢你':[1,3],'我喜欢':[1],'我是个':[1,2],'我爱你':[1,2],'我爱':[1],'我是':[1],'大家好':[2],'你好吗':[1,2],'你们好':[2],'我觉得':[1],'我想':[1],'我还':[1],'你还':[1],'在干嘛':[1],'在吗':[1],'不知道':[1]}.get(w)
 row=[p,w,n,' '.join(parts)]
 if cuts:row.append(cuts)
 rows.append(row)
# Greeting variants with explicit pronunciation and priority.
for word,reading,n in [('哈喽','ha lou',94000),('哈啰','ha luo',88000),('哈罗','ha luo',45000),('哈喽你好','ha lou ni hao',7500),('拜拜','bai bai',42000),('哇塞','wa sai',27000),('嘿嘿','hei hei',45000),('嘻嘻','xi xi',43000),('嗯嗯','en en',36000),('好嘞','hao lei',35000),('叶拼','ye pin',42000),('喽','lou',5400),('嗨','hai',4600)]:
 code=reading.replace(' ','')
 rows=[r for r in rows if r[:2]!=[code,word]]
 rows.append([code,word,n,reading]+([[2]] if word=='哈喽你好' else []))
# Context classes are attached to components, never to generated combinations.
classes={
 'flavour':'酸辣 麻辣 香辣 酸甜 泡椒 柠檬 蒜香 蒜蓉 五香 鸡汁 红油 麻酱 藤椒 蜜汁 剁椒 孜然 椒盐 香酥 糖醋 鱼香 咖喱 酱香 辣子 孜然 葱油 黑椒 椒麻 酸汤 酸菜 香菇 芝士 番茄',
 'method':'凉拌 炒 清炒 干煸 红烧 清蒸 白灼 干锅 水煮 油炸 烧烤 烤 油焖 香煎 卤 爆炒 炖',
 'food':'鸡爪 鸡翅 鸡腿 鸡肉 鸡丁 鸡排 凤爪 鸡蛋 鸡胸肉 鸡胗 鸭爪 鸭脖 鸭翅 鸭头 鸭腿 鸡汤 排骨 猪蹄 猪肉 牛肉 肥牛 牛腩 牛排 羊肉 羊排 羊肉串 猪肝 腐竹 豆腐 豆皮 豆芽 花生米 鱼片 鱼头 鲈鱼 带鱼 虾仁 大虾 小龙虾 皮蛋 土豆 土豆片 土豆丝 黄瓜 白菜 娃娃菜 木耳 莲藕 藕片 西红柿 西兰花 金针菇 茄子 青菜 肉丝 肉片 面条 米线 米粉 米饭 炒饭 拌面 凉面 汤 粉 面 鱼 虾 鸡 肉',
 'eat':'吃 想吃 爱吃 喜欢吃 点了 来份 一份 一碗 一盘 两份 一斤',
 'dispose':'倒 丢 扔 捡 清理 回收 清运 干 湿 厨余 有害 生活 可回收 其他',
 'waste':'垃圾',
 'container':'桶 袋 箱 堆 车 场 站 分类 处理 回收 清运 食品 邮件 信息 文件'
}
weights={'flavour':4200,'method':3700,'food':3500,'eat':7500,'dispose':2000,'waste':9500,'container':2100}
labels={}
for kind,items in classes.items():
 for w in items.split():labels[w]=kind
idx={(r[0],r[1]):r for r in rows}
for w,kind in labels.items():
 variants=[lazy_pinyin(w)]
 if w.endswith('爪'):variants=[variants[0][:-1]+[tail] for tail in ('zhua','zhao')]
 for parts in variants:
  code=''.join(parts)
  row=idx.setdefault((code,w),[code,w,0,' '.join(parts)])
  row[2]=max(row[2],weights[kind] if len(w)>1 else 50)
rows=list(idx.values())

rows.sort()
# Auxiliary readings deliberately stay out of the main scoring lattice.
from pypinyin import pinyin,Style
from collections import defaultdict
extra=defaultdict(list)
for cp in range(0x4e00,0xa000):
 c=chr(cp)
 for code in pinyin(c,style=Style.NORMAL,heteronym=True,errors='ignore')[:1]:
  for py in dict.fromkeys(code):
   if re.fullmatch('[a-z]+',py):extra[py].append(c)
extra={k:''.join(v) for k,v in extra.items()}
Path('lex.js').write_text('var lex='+json.dumps(rows,ensure_ascii=False,separators=(',',':'))+';var extra='+json.dumps(extra,ensure_ascii=False,separators=(',',':'))+';var labels='+json.dumps(labels,ensure_ascii=False,separators=(',',':'))+';',encoding='utf8')
print(len(rows))
from enrich import enrich
enrich(Path('lex.js'))

import train
with open('lex.js','a',encoding='utf8') as out:
 out.write(Path('addon.js').read_text(encoding='utf8'))
