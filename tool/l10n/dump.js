const fs=require('fs');
const list=JSON.parse(fs.readFileSync('build/l10n-keys.json','utf8'));
fs.writeFileSync('build/l10n-keys.tsv',list.map((u,i)=>i+'\t'+u.key.replace(/\\/g,'\\\\').replace(/\n/g,'\\n')).join('\n')+'\n');
console.log(list.length);
