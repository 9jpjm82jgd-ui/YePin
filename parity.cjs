// Test actual supplemental entries for all ten composite token families.
const fs=require('fs'),assert=require('node:assert/strict')
eval(fs.readFileSync('lex.js','utf8')+fs.readFileSync('engine.js','utf8'))
for(let index of [0,1,2]){
 const table=index===2?rare:packs[index],counts={}
 for(const [token,forms] of Object.entries(groups)){
  let count=0
  outer:for(const block of Object.values(table)){
   for(const row of block.split('|').slice(1)){
    let [code,items]=row.split(':')
    let entry=items.split(',')[0].slice(index===2?0:2)
    let word=entry.slice(0,entry.length/2),widths=entry.slice(entry.length/2),begin=0
    for(let n of widths){
     const atom=code.slice(begin,begin+Number(n)),form=forms.find(f=>atom.includes(f))
     if(form){
      const start=begin+atom.indexOf(form),s=code.slice(0,start)+token+code.slice(start+form.length)
      let edges=new Map();lookupSupplement(s,0,edges)
      assert(edges.get(s.length)?.some(([w,_,cuts])=>w===word&&cuts.flat().at(-1)===s.length),s+' '+word)
      if(++count>=100)break outer
      break
     }
     begin+=Number(n)
    }
   }
  }
  counts[token]=count
 }
 console.log(index,JSON.stringify(counts))
}
