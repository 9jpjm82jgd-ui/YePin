// A capital token denotes a single combo stroke, even when it expands to several letters.
var groups={Z:['zh'],C:['ch'],S:['sh'],N:['ng'],A:['ai','an','ang','ao'],E:['ei','en','eng','er'],I:['in','ing','ia','ie','iao','iu','ian','iang','iong'],O:['ou','ong'],U:['ua','uo','ui','uai','uan','un','uang'],V:['ve','van','vn']};
function lower(p){
 let a=0,b=lex.length;
 while(a<b){let m=(a+b)>>1;if(lex[m][0]<p)a=m+1;else b=m}
 return a
}
function rank(paths,k){
 let seen=new Set(),out=[];
 for(let row of paths.sort((a,b)=>b[1]-a[1])){
  if(!seen.has(row[0])){out.push(row);seen.add(row[0]);if(out.length>=k)break}
 }
 return out
}
// Store one offset per word, not all combinations of its abbreviations.
const buckets=new Map(),syllables=new Set(),prefixes=new Set();
for(let i=0;i<lex.length;i++){
 const parts=lex[i][3].split(' ');
 if(!buckets.has(parts[0]))buckets.set(parts[0],[]);
 buckets.get(parts[0]).push(i);
 for(const part of parts)syllables.add(part)
}
const completions=new Map();
for(const py of syllables)for(let i=1;i<=py.length;i++){
 let part=py.slice(0,i);prefixes.add(part);
 if(!completions.has(part))completions.set(part,[]);
 completions.get(part).push(py)
}
function literal(s){return Array.from(s,c=>groups[c]?(groups[c].length===1?groups[c][0]:'‹'+c.toLowerCase()+'›'):c).join('')}
// All token spans starting here. A combo key is a single indivisible token.
function spans(s,i){
 let map=new Map(),heads=[''];
 function add(py,end,cost){
  if(!map.has(py))map.set(py,[]);
  const options=map.get(py);
  if(!options.some(a=>a[0]===end))options.push([end,cost])
 }
 for(let j=i;j<s.length&&heads.length&&j<i+6;j++){
  let more=[];
  for(let base of heads)for(let letter of groups[s[j]]||[s[j]]){
   let p=base+letter;
   if(!prefixes.has(p))continue;
   more.push(p);
   let initial=/^(?:[bpmfdtnlgkhjqxrzcsyw]|[zcs]h)$/.test(p);
   if(syllables.has(p)&&!initial)add(p,j+1,0);
   if(initial&&!/^[aeiouvAEIOUVN]$/.test(s[j+1]||'')){
    for(let py of completions.get(p))add(py,j+1,5.4)
   }else if(j===s.length-1&&!initial&&(!syllables.has(p)||i>0)&&!groups[s[j]]){
    for(let py of completions.get(p))add(py,j+1,4.6)
   }
  }
  heads=more
 }
 return map
}
// Add a small local prior when adjoining words form a plausible collocation.
// Preserve an alternative per class so e.g. 倒 can survive the beam before 垃圾.
const transitions={
 eat:{flavour:2.6,food:2.4,method:2.0},
 flavour:{food:6.15,method:2.0},
 method:{food:3.3,flavour:2.1},
 food:{method:2.6},
 dispose:{waste:5.5},
 waste:{container:5.5}
};
function linkScore(left,right){
 if(!left)return 0;
 const group=links[left[left.length-1]];
 if(!group)return 0;
 const pos=group[0].indexOf(right[0]);
 return pos<0?0:parseInt(group[1][pos],16)*0.25
}
function beam(rows){
 let keep=rank(rows,6);
 let classes=new Set(keep.map(r=>r[3]));
 for(let row of rows){
  if(transitions[row[3]]&&!classes.has(row[3])&&row[1]>=keep[0][1]-8){
   keep.push(row);classes.add(row[3])
  }
 }
 return keep
}
// Bitmask for reproducible offline ablations: ICE / THU / character trigrams.
var features=7;
function setFeatures(bits){features=bits;memo.clear();initialsCache.clear()}
// Supplement keys are spelled out, but an edge consumes original keystrokes.
// Stop a branch as soon as there is no matching dictionary prefix.
function scanKeys(dict,s,i,limit,brief,emit){
 const ends=[];
 function visit(pos,base){
  if(pos>=s.length)return;
  const token=s[pos];
  if(brief&&/[aeiouvA-Z]/.test(token))return;
  for(const expansion of groups[token]||[token]){
   const code=base+expansion;
   if(code.length>limit)continue;
   const block=code.length>=3?dict[code.slice(0,4)]:null;
   if(code.length>=4&&!block)continue;
   ends.push(code.length);
   if(block){
    const idx=block.indexOf('|'+code);
    if(idx<0&&code.length>=4){ends.pop();continue}
    if(idx>=0){
     const mark=code+':',a=block.indexOf('|'+mark);
     if(a>=0){
      const first=a+mark.length+1,z=block.indexOf('|',first);
      emit(pos+1,block.slice(first,z<0?block.length:z),ends)
     }
    }
   }
   if(code.length<limit)visit(pos+1,code);
   ends.pop()
  }
 }
 visit(i,'')
}
function tokenCuts(i,widths,ends,brief){
 let target=0,j=0,cuts=[];
 for(const n of widths){
  target+=brief?1:Number(n);
  while(j<ends.length&&ends[j]<target)j++;
  if(ends[j]!==target)return null;
  j++;cuts.push(i+j)
 }
 return j===ends.length?cuts:null
}
function lookupSupplement(s,i,edges){
 for(let k=0;k<3;k++){
  if(!(features&(k===0?1:2)))continue;
  const brief=k===2;
  scanKeys(packs[k],s,i,brief?9:36,brief,(end,data,ends)=>{
   for(const item of data.split(',')){
    const sep=1+item.length/2,word=item.slice(2,sep);
    const cuts=tokenCuts(i,item.slice(sep),ends,brief);
    if(!cuts)continue;
    const freq=-parseInt(item.slice(0,2),16)/10;
    const score=brief?Math.min(freq,-10.5)-5.4*word.length-1.8:freq;
    if(!edges.has(end))edges.set(end,[]);
    const split=word.length===4&&labels[word.slice(0,2)]==='flavour'&&labels[word.slice(2)]==='food';
    edges.get(end).push([word,score,split?[cuts.slice(0,2),cuts.slice(2)]:[cuts]])
   }
  })
 }
 scanKeys(rare,s,i,30,false,(end,data,ends)=>{
  for(const entry of data.split(',')){
   const word=entry.slice(0,entry.length/2),cuts=tokenCuts(i,entry.slice(entry.length/2),ends,false);
   if(!cuts)continue;
   if(!edges.has(end))edges.set(end,[]);
   edges.get(end).push([word,-14.5-(word.length-3)*2.2,[cuts]])
  }
 })
}
function triScore(text,word){
 if(!(features&4)||!text)return 0;
 let history=text.slice(-2),score=0;
 for(let i=0;i<Math.min(word.length,2);i++){
  const row=triples[history],c=word[i];
  if(row){
   const pos=row.indexOf(c);
   if(pos>=0)score+=parseInt(row[pos+1],16)*0.29
  }
  history=(history+c).slice(-2)
 }
 return score
}
const memo=new Map();
function analyze(s){
 if(!s)return [];
 if(memo.has(s))return memo.get(s);
 const noVowels=!/[aeiouvAEIOUV]/.test(s);
 const choices=Array.from(s,(_,i)=>spans(s,i));
 const dp=Array.from({length:s.length+1},()=>[]);
 dp[0]=[['',0,[]]];
 for(let i=0;i<s.length;i++){
  if(!dp[i].length)continue;
  const heads=beam(dp[i]),edges=new Map();
  function record(row,end,penalty,cuts){
   const score=Math.log(row[2]/60000000)-penalty;
   if(!edges.has(end))edges.set(end,[]);
   let segments=[cuts];
   if(row[4]){
    let begin=0;
    segments=row[4].concat(cuts.length).map(n=>{
     let segment=cuts.slice(begin,n);begin=n;return segment
    })
   }
   edges.get(end).push([row[1],score,segments])
  }
  function walk(row,offset,pos,cost,cuts){
   if(pos>=s.length)return;
   const py=row[3],stop=py.indexOf(' ',offset);
   const next=choices[pos].get(py.slice(offset,stop<0?py.length:stop));
   if(!next)return;
   for(let [end,penalty] of next){
    let more=cuts.concat(end);
    if(stop<0)record(row,end,cost+penalty,more);
    else walk(row,stop+1,end,cost+penalty,more)
   }
  }
  for(let [py,options] of choices[i]){
   let ids=buckets.get(py);if(!ids)continue;
   for(let id of ids){
    let row=lex[id];if(row[1].length>s.length-i)continue;
    for(let [end,cost] of options){
     if(py.length===row[3].length)record(row,end,cost,[end]);
     else if(end<s.length)walk(row,py.length+1,end,cost,[end])
    }
   }
  }
  lookupSupplement(s,i,edges);
  for(let [end,rows] of edges){
   for(let [word,score,cuts] of rank(rows,48)){
    const kind=labels[word];
    for(let [text,base,segments,prev] of heads){
     const bonus=((transitions[prev]&&transitions[prev][kind])||0)+(noVowels&&(features&2)&&prev==="flavour"&&kind==="food"?1.25:0);
     dp[end].push([text+word,base+score+bonus+linkScore(text,word)+(noVowels?0:triScore(text,word)),segments.concat(cuts),kind])
    }
   }
  }
 }
 const best=rank(dp[s.length],48);
 if(memo.size>=80)memo.clear();
 memo.set(s,best);return best
}
function decode(s){return analyze(s).map(row=>row[0])}
function partsOf(s){
 if(!s)return [];
 if(initialWords(s))return [literal(s)];
 let k=s.length,top;
 while(k>0&&!(top=analyze(s.slice(0,k))[0]))k--;
 if(!top)return [literal(s)];
 let i=0,words=top[2].map(cuts=>cuts.map(j=>{
  let piece=literal(s.slice(i,j));i=j;return piece
 }).join('’'));
 if(k<s.length)words.push(literal(s.slice(k)));
 return words
}
function display(s){return partsOf(s).join('  ')}
// Build each initial once. Rank characters and words separately, so very
// frequent words do not push everyday characters off the first screen.
var initialsCache = new Map();
function initialWords(s){
 const p = /^[ZCS]$/.test(s) ? groups[s][0] : s;
 if(!/^(?:[bpmfdtnlgkhjqxrzcsyw]|[zcs]h)$/.test(p))return null;
 if(!initialsCache.has(s)){
  let chars=[],phrases=[];
  for(let i=lower(p);i<lex.length&&lex[i][0].startsWith(p);i++){
   let [,w,f]=lex[i];
   if(w.length===1)chars.push([w,f]);
   else if(w.length<=4)phrases.push([w,f]);
  }
  if(s.length===2){
   // sh/ch/zh can each also mean two initials.
   const alt=analyze(s).filter(r=>r[0].length===2).slice(0,4).map(r=>[r[0],1e9]);
   phrases.unshift(...alt)
  }
  let common=rank(chars,48).map(r=>r[0]),words=rank(phrases,12).map(r=>r[0]);
  initialsCache.set(s,common.slice(0,10).concat(words,common.slice(10),[p]));
 }
 return initialsCache.get(s)
}
function baseCandidates(s){
 if(!s)return [];
 let initial=initialWords(s);
 if(initial)return initial.map(w=>[w,s.length]);
 let full=analyze(s),best=full.map(r=>[r[0],s.length]);
 if(full.length&&full[0][2].flat().length===1)return best;
 // Offer a complete leading word without consuming what follows.
 let boundary=full.length?full[0][2][0].slice(-1)[0]:0;
 if(boundary&&boundary<s.length){
  let leading=decode(s.slice(0,boundary))[0];
  if(leading&&leading.length>1)best.splice(6,0,[leading,boundary]);
 }
 // Keep an escape route for an unusual character or a not-yet-complete syllable.
 for(let k=Math.min(s.length-1,6);k>0;k--){
  let lead=s.slice(0,k),a=(initialWords(lead)||decode(lead)).filter(w=>w.length===1&&/^[一-龥]$/.test(w));
  if(a.length){best.splice(10,0,...a.slice(0,12).filter(w=>!best.some(r=>r[0]===w)).map(w=>[w,k]));break}
 }
 return best
}
function baseFirst(s){return (initialWords(s)||decode(s))[0]||s.toLowerCase()}

// Only user-confirmed entries can be persisted. The composition is transient.
const personal=new Map();
let assembling=null,proposal=null;
function restorePersonal(json){
 try{
  const rows=JSON.parse(json);
  if(!Array.isArray(rows))return;
  for(const pair of rows.slice(-200)){
   if(Array.isArray(pair)&&pair.length===2&&typeof pair[0]==='string'&&typeof pair[1]==='string'&&
     /^[a-zA-Z]{2,36}$/.test(pair[0])&&/^[一-鿿]{2,12}$/.test(pair[1]))personal.set(pair[0],pair[1])
  }
 }catch(_){}
}
function cancelLearning(){assembling=null;proposal=null}
function recordPick(s,word,n){
 proposal=null;
 if(!s||!n||!/^[一-鿿]+$/.test(word)){cancelLearning();return}
 if(!assembling||assembling.rest!==s)assembling={key:s,rest:s,text:''};
 assembling.text+=word;assembling.rest=s.slice(n);
 if(assembling.rest)return;
 const {key,text}=assembling;assembling=null;
 if(text.length>=2&&text.length<=12&&key.length>=2&&first(key)!==text)proposal=[key,text]
}
function persistAction(s){
 if(s)personal.delete(s);
 else if(proposal){
  personal.delete(proposal[0]);personal.set(...proposal);
  if(personal.size>200)personal.delete(personal.keys().next().value)
 }
 cancelLearning();return JSON.stringify(Array.from(personal))
}
function first(s){return personal.get(s)||baseFirst(s)}
function candidates(s){
 if(!s){
  const idle=Array.from('我你那这不但在哈一是的有了好他就也都和还要吗会没来去',w=>[w,0]);
  if(proposal)idle.unshift(['记住「'+proposal[1]+'」',-1]);
  return idle
 }
 let list=baseCandidates(s);
 const initial=initialWords(s);
 if(!initial){
  const top=analyze(s)[0];
  let n=top?top[2][0][0]:0;
  if(!n)for(let i=Math.min(s.length,6);i>0;i--)if(extra[s.slice(0,i)]){n=i;break}
  if(n){
   const code=s.slice(0,n);
   const singles=initialWords(code)||decode(code);
   const chars=new Set(singles.filter(w=>/^[一-鿿]$/.test(w)));
   if(Object.hasOwnProperty.call(extra,code))for(const w of extra[code])chars.add(w);
   if(n<s.length&&chars.size){
    const pick=chars.values().next().value;
    list=list.filter(([w,k])=>k!==n||w!==pick);
    list.splice(3,0,[pick,n])
   }
   const seen=new Set(list.map(([w])=>w));
   for(const w of chars)if(!seen.has(w))list.push([w,n])
  }
 }
 if(personal.has(s)){
  const w=personal.get(s);
  list=list.filter(r=>r[0]!==w);list.unshift([w,s.length]);
  list.splice(4,0,['忘记「'+w+'」',-1])
 }
 return list
}
