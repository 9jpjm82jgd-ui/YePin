from pypinyin import lazy_pinyin
from pathlib import Path
import json
phrases="""马上就要下雨了 打车去机场 你今天怎么了 我已经到公司了 下次见 我不太清楚 我现在有点忙 晚上一起吃饭 我马上就到 有空给我回个电话
杭州东站 上海虹桥火车站 嘉定新城 北京南站 杭州西湖 广州白云机场 上海交通大学 浦东国际机场 上海迪士尼乐园 东方明珠
东坡肉 叫花鸡 龙井虾仁 松鼠桂鱼 四川火锅 红烧狮子头 鱼香茄子 酸菜鱼 桂花糯米藕 螺蛳粉
数据库连接 操作系统 机器学习 深度学习 编程语言 应用程序 自定义键盘 缓存命中率 文件管理器 恢复出厂设置""".split()
Path('new.json').write_text(json.dumps({w:''.join(lazy_pinyin(w)) for w in phrases},ensure_ascii=False))
