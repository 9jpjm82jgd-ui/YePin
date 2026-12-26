const fs=require('fs'),vm=require('vm')
const sample=`今天晚上吃什么 明天几点起床 你现在在哪里 回家路上注意安全 下雨记得带伞 我还没有吃饭 记得给我打电话 等我一下 你什么时候回来 我到家了 这件衣服多少钱 我想喝杯咖啡 帮我拿一下快递 请问怎么走 今天有点冷 手机没电了 我先去洗澡 还有多久能到 你吃饭了吗 这个多少钱 周末一起出去玩 我刚刚睡醒 早点休息 我在地铁站 门口等你
红烧牛肉面 香菇炖鸡 西红柿炒鸡蛋 清炒土豆丝 鱼香肉丝 宫保鸡丁 麻婆豆腐 可乐鸡翅 番茄炒蛋 青椒肉丝 回锅肉 红烧茄子 白切鸡 冰糖葫芦 蛋炒饭 油焖大虾 牛肉炒饭 小笼包 鸡蛋灌饼 蒜蓉西兰花
打开浏览器 保存文件 重启电脑 下载软件 我的键盘 输入密码 网络连接失败 人工智能模型 我在写代码 手机充电器 电脑显示器 安装系统 系统更新 运行程序 关闭窗口`.split(/\s+/)
const tests=JSON.parse(fs.readFileSync('cases.json'))
for(let dir of process.argv.slice(2)){
 const ctx=vm.createContext({})
 for(let f of ['lex','engine'])vm.runInContext(fs.readFileSync(dir+'/'+f+'.js','utf8'),ctx)
 let n=0,k=0;for(let w of sample){let s=tests[w],a=ctx.candidates(s).map(r=>r[0]);if(a[0]===w)n++;else console.log(w,a[0]);if(a.slice(0,5).includes(w))k++}
 console.log(dir,n,k,sample.length)
}
