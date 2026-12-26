const fs=require('fs'),vm=require('vm')
const tests=['cases','new'].map(f=>JSON.parse(fs.readFileSync(f+'.json')))
const ctx={};vm.runInNewContext(['lex','engine'].map(f=>fs.readFileSync(f+'.js','utf8')).join('\n'),ctx)
const out={}
for(const bits of [0,1,2,3,7]){
 ctx.setFeatures(bits)
 out[bits]=tests.map(cases=>{
  let top=0,five=0,all=[]
  for(let [word,code] of Object.entries(cases)){
   const w=ctx.candidates(code).slice(0,5).map(a=>a[0])
   if(w[0]===word)top++
   if(w.includes(word))five++
   all.push([word,code,w])
  }
  console.log(bits,top,five)
  return all
 })
 console.log('xihucuyu',ctx.first('xihucuyu'),ctx.first('xhcy'))
 fs.writeFileSync('scores.json',JSON.stringify(out))
}
