// Extracts Dart string literals (with interpolation holes) that contain Cyrillic.
const fs=require('fs'),path=require('path');
const dir=process.argv[2]||'lib';
const cyr=/[А-Яа-яЁё]/;
function scan(src,file,out){
  let i=0,n=src.length;
  function str(start){ // at opening quote (after optional r)
    let raw=false; if(src[i]==='r'){raw=true;i++;}
    const q=src[i]; let triple=src.substr(i,3)===q+q+q; i+=triple?3:1;
    let parts=[''],holes=[];
    while(i<n){
      const c=src[i];
      if(triple? src.substr(i,3)===q+q+q : c===q){ i+=triple?3:1; break; }
      if(!raw && c==='\\'){ const e=src[i+1]; const map={n:'\n',t:'\t',r:'\r',"'":"'",'"':'"','\\':'\\','$':'$'}; parts[parts.length-1]+=(map[e]!==undefined?map[e]:e); i+=2; continue; }
      if(!raw && c==='$'){
        if(src[i+1]==='{'){ i+=2; const s=i; let depth=1; while(i<n&&depth>0){ const d=src[i]; if(d==="'"||d==='"'||(d==='r'&&(src[i+1]==="'"||src[i+1]==='"')&&!/[A-Za-z0-9_]/.test(src[i-1]))){ str(i); continue;} if(d==='{')depth++; else if(d==='}')depth--; i++; } holes.push(src.slice(s,i-1)); parts.push(''); continue; }
        const m=/^[A-Za-z_][A-Za-z0-9_]*/.exec(src.slice(i+1)); if(m){ holes.push(m[0]); parts.push(''); i+=1+m[0].length; continue; }
      }
      parts[parts.length-1]+=c; i++;
    }
    const lit={file,pos:start,end:i,parts,holes};
    out.push(lit); return lit;
  }
  while(i<n){
    const c=src[i];
    if(c==='/'&&src[i+1]==='/'){ while(i<n&&src[i]!=='\n')i++; continue; }
    if(c==='/'&&src[i+1]==='*'){ i=src.indexOf('*/',i)+2; continue; }
    if(c==="'"||c==='"'){ str(i); continue; }
    if(c==='r'&&(src[i+1]==="'"||src[i+1]==='"')&&!/[A-Za-z0-9_]/.test(src[i-1]||' ')){ str(i); continue; }
    i++;
  }
}
const all=[];
for(const f of fs.readdirSync(dir).filter(f=>f.endsWith('.dart')&&!f.startsWith('lang')).sort()){
  const src=fs.readFileSync(path.join(dir,f),'utf8'); const out=[]; scan(src,f,out);
  // merge adjacent literals separated only by whitespace
  out.sort((a,b)=>a.pos-b.pos);
  const top=out.filter(a=>!out.some(b=>b!==a&&b.pos<a.pos&&b.end>a.end));
  const merged=[];
  for(const l of top){ const p=merged[merged.length-1]; if(p&&/^\s*$/.test(src.slice(p.end,l.pos))){ p.parts[p.parts.length-1]+=l.parts[0]; p.parts.push(...l.parts.slice(1)); p.holes.push(...l.holes); p.end=l.end; } else merged.push({...l,parts:[...l.parts],holes:[...l.holes]}); }
  // nested literals (inside holes) are also separate keys
  const nested=out.filter(a=>out.some(b=>b!==a&&b.pos<a.pos&&b.end>a.end));
  for(const l of [...merged,...nested]){ const key=l.parts.join('{}'); if(cyr.test(key)) all.push({file:f,key,holes:l.holes.length}); }
}
const uniq=new Map(); for(const a of all){ if(!uniq.has(a.key)) uniq.set(a.key,{key:a.key,holes:a.holes,files:new Set()}); uniq.get(a.key).files.add(a.file); }
const list=[...uniq.values()].map(u=>({key:u.key,holes:u.holes,files:[...u.files]}));
fs.writeFileSync(process.argv[3]||'build/l10n-keys.json',JSON.stringify(list,null,0));
const chars=list.reduce((s,u)=>s+u.key.length,0);
console.log('literals',all.length,'unique',list.length,'with holes',list.filter(u=>u.holes).length,'chars',chars);
const per={}; for(const u of list){ const f=u.files[0]; per[f]=per[f]||[0,0]; per[f][0]++; per[f][1]+=u.key.length; }
console.log(Object.entries(per).sort((a,b)=>b[1][1]-a[1][1]).map(([f,[c,l]])=>`${f} ${c} ${l}`).join('\n'));
