import {createHash} from 'node:crypto';
const hourInMakassar = new Intl.DateTimeFormat('en-GB', {
  timeZone:'Asia/Makassar',hour:'2-digit',hourCycle:'h23'
});
export function isDue(task,time) {
  return task.kind==='task' && task.done!==true && task.deleted!==true &&
    [15,60,1440].includes(task.remind) && Number.isSafeInteger(task.due) &&
    time>=task.due-task.remind*60000 && time<task.due;
}
export function permitted(device,uid,digest,time) {
  if (!device || device.uid!==uid || typeof device.token!=='string' || !device.token) return false;
  if (digest!==createHash('sha256').update(device.token).digest('hex')) return false;
  const hour=Number(hourInMakassar.format(new Date(time)));
  return device.quiet===false || (hour>=7 && hour<22);
}
export function reminder(task,device,time){
  if(!isDue(task,time)) throw new Error('Ineligible task');
  return {token:device.token,notification:{title:'Studia',body:device.en?'A deadline is approaching.':'Ada tugas mendekati tenggat.'},
    android:{ttl:Math.min(task.due-time,3600000),notification:{tag:'studia-'+createHash('sha256').update(String(task.id)).digest('hex').slice(0,20)}}};
}
