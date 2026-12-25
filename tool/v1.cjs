// Development-only parity runner against the original TypeScript, synthetic input only.
const root='../../cycle-pair/src/data/';
const qr=require(root+'AnimatedQrTransfer.ts');
const api=require(root+'PartnerSnapshot.ts');
const profile=require(root+'CycleProfileSettings.ts');
let state=qr.createEmptyAnimatedQrAssemblyState();
let result;
for(const frame of JSON.parse(process.argv[2]).reverse()){
 result=qr.mergeAnimatedQrFrame(state,frame);
 state=result.state;
}
const check=api.parsePartnerSnapshotJson(result.payload);
if(!check.ok||check.snapshot.phase!=='menstrual'||check.snapshot.dayStatus!=='low_energy'||!check.snapshot.nextPeriodWindow)process.exit(1);
const s=api.buildPartnerSnapshot({phase:'luteal',dayStatus:'need_hugs',careChecklist:['warm_tea']},{enabled:true,sharePhase:true,shareDayStatusAndCare:true},'2026-12-25T12:00:00Z');
const cases=Array.from({length:100},(_,i)=>{
 const intervals=Array.from({length:i%15},(_,j)=>14+((i*7+j*17)%80));
 const stats=profile.computeAutoTypicalLengths([0,...intervals].map(cycleLength=>({cycleLength,periodLength:1})));
 return {intervals,median:stats.cycleLength,duration:stats.periodLength};
});
process.stdout.write(JSON.stringify({frames:qr.encodeAnimatedQrFrames(JSON.stringify(s),55).reverse(),cases}));
