# 叶拼 1.0.8 Alpha

## iOS 键盘触控（1.0.18 Alpha）

- Keyboard.swift 在触摸开始时处理字母和附近键缝。候选、箭头和功能键仍由 UIKit 处理。传给 touch.js 的坐标按水平和垂直键距归一化。脚本缺失时退回原生按键。
- touch.js 与 engine.js 共享 JavaScriptCore 环境。只在相邻字母距离相近时使用拼音前缀、各键偏移和离散程度打分。最多移动约 0.12 个水平键距。上下文仅来自未提交的拼音，组合键仍算一笔。点选部分候选只确认已消费的触点。短时间内删除一笔并改按邻键，可在确认后更新邻键统计。切页、取消、切换文档或重置时清空待学习触点。
- 运行 node scripts/TestTouch.cjs 测试完整词库下的热区判定。没有词库时可加 --fixture 使用小型测试词表。用 bash scripts/ios.sh 检查布局、编译及扩展资源。真机回归应包含双指按住 ⇧、快速连点同一键、横竖屏、部分选词、退格重打、箭头两侧边界和关停或重置学习。

## 1.0.8 组合键修复

全拼 pofang、p o f a ⇧ n 和 p o f ⇧ a 都应首选「破防」。打开组合的 n 代表 ng，a 则保留 ai、an、ang、ao 四种路径。所有词表均按展开后的拼音访问，音节边界映射回原始触键。退格一次撤销一个组合。组合候选可能因新匹配的读音和词条改变次序。手动记词仍按原始按键序列保存。

## 1.0.7 试验版

优先试 xihucuyu、xhcy 和 woxiangchixihucuyu。全拼用雾凇基础词表裁剪版和 THUOCL 饮食、IT、地名数据，THUOCL 另建部分简拼索引。按词长和频率筛选，重复候选只取最高分。三元模型来自雾凇 base 和 ext 的词条内部加权计数，保留 78,992 个量化转移，按当前拼音串的分词边界重排。没有读取上文。纯简拼不加三元分，以保留常用组合。简拼与全拼覆盖不同。

雾凇自带部分 THUOCL 数据，两个词源有重叠。雾凇数据及由其转换的词表和统计数据沿用 GPL-3.0。本实验随附原始输入、许可证和转换脚本，未变更此前工程自身的授权。使用了清华大学开放中文词库。详见 Notices.txt、Sources/LICENSE 和 Sources/THU.md。若准备闭源分发或上架，请先复核相关许可和分发方式。1.0.6 可独立保留。

运行 python lex.py 会依次执行 enrich.py 和 train.py，再运行 python build.py。完整原始数据均在 Sources，构建不用 GitHub。验证用 node test.cjs 和 node browser.mjs。对照结果见 Results.md，复现请执行 node compare.cjs 和 python report.py。scores.json 保存逐条前五。约 13.2 MiB 的 HTML 可独立离线打开。iOS 尚未验证真机内存及启动耗时。

1.0.6 新增低频全拼索引和相邻字转移评分。可试 tangculiji、tclj、lijichufa。运行 node bench.cjs . 可查看 60 条手选短句在当前版本的实际候选排名。

1.0.5 增加本次拼音串内的相邻词搭配评分，首批覆盖口味、烹调、食材与垃圾处理相关词。可试 suanlajizhua、sljz、daolaji。没有读取输入框前文，也没有接入通用语义模型。

试打 halou，首选「哈喽」。输入新词的完整拼音，例如 hamiao，在候选栏点「哈」再点「喵」，然后点「记住」。下次用同一串按键时「哈喵」排在第一，点「忘记」恢复。如果是多音字或冷门字，建议用全拼并展开选择。单字补充表来自 pypinyin 对基本汉字区 U+4E00–U+9FFF 的可用读音，不保证覆盖所有汉字。词频评分不会自动识别所有新词。

仅手动确认的词和对应按键序列保存在本地，最多 200 条。网页使用 localStorage，受浏览器、文件路径和预览沙盒影响，禁止存储时只在本页有效。键盘扩展使用自身 UserDefaults。清空编辑框不删除记词。不要保存私密内容。

网页版已移除键盘下方的模式提示。候选栏支持触屏横滑、鼠标拖动及滚轮浏览。点右侧箭头展开后可上下滚动。

单独输入声母时会列出常用单字和词语，按空格选第一项，点最后一项可以输入字母。支持 zh、ch、sh 及对应的组合键。支持连续声母和简全拼混输。试打 gg、nh、nhsj、nihao、woxhn。预编辑栏用 ’ 分音节，词组之间网页分块，iOS 以空格分开。组合韵母保留 ‹a› 等标记。断词随首选路径更新，部分短语带人工词界，未匹配到常用词时会逐字拼接。

“叶拼”是工程暂用名。解压后双击 Leaf.html，在 Windows 的 Edge 或 Chrome 里离线试打。页面无需安装，不会替换系统输入法。iOS 文件预览可能不执行脚本。

## 试打

保留第二版小写键位。三行依次为 qwrxymteuo、fshnglkia、czjdbpv。绿色键为 a e i o u v，v 表示 ü。先试普通全拼，再试以下操作。

|想输入|按键顺序|
|---|---|
|你好|n i h ⇧ a 空格|
|你还|n i h ⇧ a 后点第二个候选|
|上海|双击 ⇧，按 s a h a 空格，再点 ⇧ 退出|
|欢迎|h ⇧ u y ⇧ i 空格|
|中国|⇧ z o n g g u o 空格|
|，。|逗号键，再点 ⇧ 和同一个键|

⇧ 单击只组合一次，双击锁定，按住时可用另一指点字母。组合键旁的 + 表示有多种韵母。横滑候选栏可查看更多。输入未完成时可先选字，再继续输入。空格确认整串首选，没有完整解码时会送出字母。退格先撤一笔，再删正文。数字页点 abc 返回。网页“演示”会替换未确认的拼音。

## 在 iPhone 运行

工程面向 iPhone，最低 iOS 16。Mac 上用 Xcode 打开 Leaf.xcodeproj。无需装第三方 SDK。两个 target 的 Signing & Capabilities 里选择自己的 Team，将主应用标识 com.example.YePin 换为唯一标识，扩展标识使用同一标识加 .keyboard。选择 Leaf 主应用并运行到设备。进入设置 → 通用 → 键盘 → 键盘 → 添加新键盘，选“叶拼”。回到主应用试打框，长按地球切换。键盘可在未开启完全访问时进行离线输入。移除时在同一设置页删除该键盘。

可在装有 Xcode 的 Mac 上先做模拟器构建检查。

```sh
xcodebuild -project Leaf.xcodeproj -target Leaf -sdk iphonesimulator -configuration Debug CODE_SIGNING_ALLOWED=NO build
```

## 工程和测试

- App.swift 为安装指南和试打框。Keyboard.swift 为 UIKit 键盘扩展，使用 JavaScriptCore 调用内置脚本。没有远程脚本、网络请求或按键日志。
- engine.js 将一次组合键视为单个 token，枚举可行拼写，按排序词库做音节与声母匹配，用词频分数合并不同分词路径。每个位置保留有限条路径。常用短语有手工权重，支持手动记词。大写 token 仅供内部标记。
- lex.js 内置 82,032 条主词条、67,085 条全拼补充词及 102,777 条相邻字统计。数据由 jieba 0.42.1、pypinyin 0.56.0、Pinyin2Hanzi 0.1.1 和手工词条生成。多音字或专名可能缺读音。许可证见 Notices.txt。
- 修改词库时使用 Python 3，执行 python -m pip install jieba==0.42.1 pypinyin==0.56.0 Pinyin2Hanzi==0.1.1 和 python lex.py。修改网页、解码器或词库后执行 python build.py 重新打包网页。直接使用成品无需 Python。
- Node.js 下运行 node test.cjs 检查全拼、组合键、400 种双声母及词界。Linux 上另可安装 npm install @sparticuz/chromium puppeteer-core 后运行 node browser.mjs，测试移动视口点按、状态和页面宽度。
- 已在 Linux 检查 Swift 语法树、项目对象及 plist。尚未在 Xcode 编译、签名或真机测试。Preview.png 为浏览器截图。网页单独提供清空、复制和展开候选，iOS 通过系统代理写入文本，候选栏可横滑。
- 暂未实现轨迹滑动、跨指轨迹排序、自动记词、上下文语言模型、长按精确选韵母、空格触控板和完整系统表情库。现阶段适合验证键位和组合拼音。不要在试打页面输入敏感信息。

## iOS 键盘回归测试

- `node scripts/TestTouch.cjs --fixture` 使用小词表测试自适应触控，包括固定种子的 50,000 步混合操作。仓库根目录的 `node test.cjs` 使用完整词库运行同一组测试。
- 在安装了 iOS 模拟器运行时的 Mac 上执行 `bash scripts/test-ui.sh`。脚本创建独立模拟器，加载实际键盘控件和词库，使用模拟的 UITextDocumentProxy 检查预编辑、确认、退格、切页、图标与切换输入框。结束时删除专用模拟器。
- CI 中以日志中的 `YePin keyboard UI checks passed` 为运行通过依据。模拟器运行时缺失时只会编译测试程序，不能算作交互验证。启动、安装或测试超时会报错。模拟输入框没有覆盖第三方 App 的行为，手势、震动、双指连续点按和视觉反馈还需真机验证。
