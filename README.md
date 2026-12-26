# 叶拼 · YePin

**iOS 1.0.16 Alpha**　在候选栏下滑或轻点最右侧即可展开候选和设置。点「试震」测试按键反馈。iOS 26 及以上的 iPhone 竖屏默认请求 238 pt，保留已保存的高度选择。主应用可记录系统键盘高度并试震。数字页点「#+=」查看更多符号，点「拼音」返回。长按地球键可选择系统表情符号。下方预览为 1.0.8 网页版。

为 iPhone 双拇指输入设计的离线中文键盘。左手找辅音，右手在六个浅绿色元音键上补齐拼音。可从普通全拼开始，逐渐加入简拼和组合键。

[试用版公告](RELEASE.md) · [下载与版本记录](../../releases) · [iOS 构建](../../actions/workflows/ios.yml) · [反馈问题](../../issues)

<img src="Preview.png" width="320" alt="叶拼离线试打页面，展示组合键输入破防">

## 试打

下载 [Leaf.html](Leaf.html) 后用浏览器打开。网页只在试打框内输入。要在其他 App 中使用，请安装 iOS 键盘扩展。

| 想输入 | 依次点击 |
|---|---|
| 你好 | n i h ⇧ a |
| 破防 | p o f a ⇧ n |
| 欢迎 | h ⇧ u y ⇧ i |
| 西湖醋鱼 | x h c y |

点一下 ⇧ 组合下一笔，按住可连续用，双击锁定，再点退出。组合模式下逗号键变为句号。空格确认首选，横滑查看候选。手动选择「记住」后，相同按键可优先显示该词。

## iPhone 安装

最低目标为 iOS 16。用 Xcode 打开 Leaf.xcodeproj，为 Leaf 和 LeafKeyboard 选择同一开发团队。将主应用 ID 改成唯一值，扩展 ID 使用主应用 ID 加 .keyboard。选择 Leaf 和连接的 iPhone，运行后进入「设置 → 通用 → 键盘 → 键盘 → 添加新键盘 → 叶拼」。

在「文件」里解压 YePin-1.0.16-Store.zip 一次，取出 YP16.ipa。GitHub Actions 构建的 IPA 未签名，不能直接点开安装。主应用与键盘扩展都要签名。Alpha 版尚未完成真机内存和稳定性验证。

## 隐私与限制

拼音解码使用本地词库，不需要完全访问权限。只有点「记住」才保存词条和对应按键序列，最多 200 条。网页使用 localStorage，键盘扩展使用自己的 UserDefaults。点「忘记」可移除对应条目。浏览器存储受文件路径和沙盒限制。

本版支持点按输入和按住组合键，尚未支持双指滑行解码。排行榜使用当前输入串内的统计信息，可能出现同音词误选。

## 开发与数据

运行 `node test.cjs` 和 `node parity.cjs` 验证解码。运行 `python3 build.py` 生成单文件网页。Mac 上执行 `bash scripts/ios.sh` 生成未签名 IPA。详见 [开发指南](DEVELOPMENT.md) 和 [词库对照测试](Results.md)。

使用了清华大学开放中文词库。雾凇拼音数据与衍生统计保留 GPL-3.0 许可。第三方数据、转换脚本和声明见 [Sources](Sources)、[Notices.txt](Notices.txt) 和 [train.py](train.py)。公开仓库不改变各项材料的授权。
