// Wraps plain-string sink arguments (tooltip:, labelText: …) in tr()/trn().
const fs=require('fs'),path=require('path');
const names=['tooltip','labelText','hintText','helperText','errorText','helpText','label','semanticLabel','semanticsLabel','cancelText','confirmText','fieldLabelText','fieldHintText','prefixText','suffixText','counterText'];
const nullable=new Set(['errorText','helperText','counterText','prefixText','suffixText']);
function skipString(src,i){ // i at quote or r-quote; returns index after literal
  if(src[i]==='r')i++; const q=src[i]; const triple=src.substr(i,3)===q+q+q; i+=triple?3:1;
  while(i<src.length){ const c=src[i];
    if(triple? src.substr(i,3)===q+q+q : c===q) return i+(triple?3:1);
    if(c==='\\'){i+=2;continue;}
    if(c==='$'&&src[i+1]==='{'){ i+=2; let d=1; while(i<src.length&&d>0){ const e=src[i]; if(e==="'"||e==='"'){ i=skipString(src,i); continue;} if(e==='{')d++; else if(e==='}')d--; i++; } continue; }
    i++; }
  return i; }
let total=0;
for(const f of fs.readdirSync('lib').filter(f=>f.endsWith('.dart')&&!f.startsWith('lang'))){
  const p=path.join('lib',f); let src=fs.readFileSync(p,'utf8'); let out='',i=0,changed=0;
  while(i<src.length){ const c=src[i];
    if(c==='/'&&src[i+1]==='/'){ const e=src.indexOf('\n',i); const j=e<0?src.length:e; out+=src.slice(i,j); i=j; continue; }
    if(c==="'"||c==='"'){ const j=skipString(src,i); out+=src.slice(i,j); i=j; continue; }
    const m=/^([A-Za-z]+)(\s*:\s*)/.exec(src.slice(i,i+40));
    if(m&&names.includes(m[1])&&!/[A-Za-z0-9_.$]/.test(src[i-1]||' ')){
      let j=i+m[0].length,start=j,depth=0;
      while(j<src.length){ const d=src[j]; if(d==="'"||d==='"'){ j=skipString(src,j); continue;} if('([{'.includes(d))depth++; else if(')]}'.includes(d)){ if(depth===0)break; depth--; } else if(d===','&&depth===0)break; j++; }
      const expr=src.slice(start,j); const t=expr.trim();
      const widget=/^(const\s+)?[A-Z_][A-Za-z0-9_.]*\s*\(/.test(t)||/^const\b/.test(t);
      const plainId=/^[a-z_][A-Za-z0-9_]*$/.test(t)&&m[1]==='label'; // label: widgetVar
      if(t&&!widget&&t!=='null'&&!/^trn?\(/.test(t)&&!(plainId&&!/^(label|name|title|text|caption)$/.test(t))&&/[А-Яа-яЁё'"$a-z]/.test(t)&&!/^[0-9.]+$/.test(t)){
        const fn=nullable.has(m[1])||/\bnull\b/.test(t)?'trn':'tr';
        const lead=expr.match(/^\s*/)[0], trail=expr.match(/\s*$/)[0];
        out+=m[0]+lead+fn+'('+t+')'+trail; i=j; changed++; continue; }
    }
    out+=c; i++; }
  if(changed){ fs.writeFileSync(p,out); total+=changed; console.log(f,changed); }
}
console.log('total',total);
