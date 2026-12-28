const fs=require('fs'); const read=p=>JSON.parse(fs.readFileSync(p,'utf8').replace(/^\uFEFF/,''));
const d=read('tool/l10n/en.json'), p=read('tool/l10n/patch.json'); Object.assign(d,p); fs.writeFileSync('tool/l10n/en.json',JSON.stringify(d,null,1)); console.log('patched',Object.keys(p).length);
