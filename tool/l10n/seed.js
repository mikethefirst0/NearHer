// One-time seed: numbered translation parts + the key list they were written against -> en.json.
const fs=require('fs');
const un=s=>s.replace(/\\(\\|n)/g,(m,c)=>c==='n'?'\n':'\\');
const keys={};
for(const line of fs.readFileSync('tool/l10n/seed/keys.tsv','utf8').split(/\r?\n/)){ if(!line)continue; const t=line.indexOf('\t'); keys[+line.slice(0,t)]=un(line.slice(t+1)); }
const dict={}; let problems=0;
for(const f of fs.readdirSync('tool/l10n/seed').filter(f=>/^part-\d+\.txt$/.test(f)).sort()){
  for(const line of fs.readFileSync('tool/l10n/seed/'+f,'utf8').split(/\r?\n/)){
    if(!line.trim())continue; const t=line.indexOf('\t'); const id=+line.slice(0,t); const en=un(line.slice(t+1));
    const k=keys[id]; if(k===undefined){console.log('no key',id);problems++;continue;}
    if(en!=='@skip'){ const a=(k.match(/\{\}/g)||[]).length,b=(en.match(/\{\}/g)||[]).length; if(a!==b){console.log('holes',id,a,b);problems++;} }
    dict[k]=en;
  }
}
fs.writeFileSync('tool/l10n/en.json',JSON.stringify(dict,null,1));
console.log('seeded',Object.keys(dict).length,'of',Object.keys(keys).length,'problems',problems);