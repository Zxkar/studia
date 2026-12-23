// Single-project desktop worker. Tokens never appear in logs or arguments.
import {createHash,randomBytes} from 'node:crypto';
import {createRequire} from 'node:module';
import {join} from 'node:path';
import {isDue,permitted,reminder} from './policy.mjs';
import {pathToFileURL} from 'node:url';
const project='studia-planner-241011064';
const parent='projects/'+project+'/databases/(default)/documents';
const fs='https://firestore.googleapis.com/v1/';
const msg='https://fcm.googleapis.com/v1/projects/'+project+'/messages:send';
const digest=s=>createHash('sha256').update(s).digest('hex');
const safeId=s=>/^[A-Za-z0-9_-]{1,128}$/.test(s);
export function fields(o){
 return Object.fromEntries(Object.entries(o).map(([k,v])=>[k,typeof v==='number'?{integerValue:String(v)}:typeof v==='boolean'?{booleanValue:v}:{stringValue:String(v)}]));
}
function decode(doc){
 return Object.fromEntries(Object.entries(doc?.fields??{}).map(([k,v])=>[k,v.stringValue??v.booleanValue??(v.integerValue==null?null:Number(v.integerValue))]));
}
async function credentials(){
 const auth=createRequire(import.meta.url)(join(process.env.APPDATA,'npm','node_modules','firebase-tools','lib','auth.js'));
 const account=auth.getGlobalDefaultAccount();
 if(!account)throw Error('CLI login required');
 return (await auth.getAccessToken(account.tokens.refresh_token,['https://www.googleapis.com/auth/cloud-platform'])).access_token;
}
export async function client(){
 const token=await credentials();
 return async function call(endpoint,body,method=body?'POST':'GET',allowed=[]){
  const r=await fetch(endpoint===msg?msg:fs+endpoint,{method,headers:{Authorization:'Bearer '+token,'Content-Type':'application/json'},body:body?JSON.stringify(body):undefined,signal:AbortSignal.timeout(16000)});
  if(allowed.includes(r.status))return null;
  if(!r.ok)throw Error('HTTP '+r.status);
  return r.json();
 };
}
export async function dispatch({send=false,onlyUID='',test=false,transport=null}={}){
 const call=transport??await client(),counts={devices:0,proofs:0,approved:0,eligible:0,sent:0,duplicates:0,errors:0};
 const devices=await call(parent+':runQuery',{structuredQuery:{from:[{collectionId:'devices',allDescendants:true}]}});
 for(const {document:doc} of devices){
  if(!doc)continue;
  const parts=doc.name.slice(parent.length+1).split('/');
  const [root,uid,collection,id]=parts;
  if(parts.length!==4||root!=='users'||collection!=='devices'||!safeId(uid)||!safeId(id)||onlyUID&&uid!==onlyUID)continue;
  const d=decode(doc);
  if(!d.token||typeof d.token!=='string'||d.uid!==uid||d.enabled!==true||(test!==(d.qa===true)))continue;
  counts.devices++;
  try{
   const base=parent+'/users/'+uid;
   const proof=base+'/approvedDevices/'+id;
   const record=decode(await call(proof,null,'GET',[404]));
   const hash=digest(d.token),now=Date.now();
   if(record.digest!==hash){
    if(!send)continue;
    if(record.pending===hash&&record.expires>now&&typeof d.answer==='string'&&digest(d.answer)===record.expected){
     await call(proof,{fields:fields({digest:hash,verifiedAt:now})},'PATCH');
     await call(doc.name+'?updateMask.fieldPaths=confirmed&updateMask.fieldPaths=answer&currentDocument.exists=true',{fields:fields({confirmed:true})},'PATCH',[404,409]);
     counts.approved++;
    }else{
     if(record.expires>now||!Number.isSafeInteger(d.requestedAt)||Math.abs(d.requestedAt-now)>300000)continue;
     const nonce=randomBytes(24).toString('hex');
     await call(proof,{fields:fields({pending:hash,expected:digest(nonce),expires:now+180000})},'PATCH');
     await call(msg,{message:{token:d.token,data:{kind:'studia-verify',uid,device:id,nonce},android:{ttl:'120s',priority:'high'}}});
     counts.proofs++;continue;
    }
   }
   if(record.digest===hash&&d.confirmed!==true&&send){
    await call(doc.name+'?updateMask.fieldPaths=confirmed&currentDocument.exists=true',{fields:fields({confirmed:true})},'PATCH',[404,409]);
   }
   if(!permitted(d,uid,hash,now))continue;
   const tasks=await call(base+':runQuery',{structuredQuery:{from:[{collectionId:'items'}],where:{fieldFilter:{field:{fieldPath:'kind'},op:'EQUAL',value:{stringValue:'task'}}},select:{fields:['due','kind','done','deleted','remind'].map(fieldPath=>({fieldPath}))}}});
   for(const {document:task} of tasks){
    if(!task)continue;
    const x=decode(task);
    if(!isDue(x,Date.now()))continue;
    const key=digest(task.name+'|'+x.due+'|'+id);
    const path=base+'/dispatch/'+key;
    counts.eligible++;
    if(!send)continue;
    const reserved=await call(path+'?currentDocument.exists=false',{fields:fields({status:'reserved',at:Date.now()})},'PATCH',[409,412]);
    if(!reserved){counts.duplicates++;continue;}
    const current=await call(task.name,null,'GET',[404]);
    const fresh=decode(current),device=decode(await call(doc.name,null,'GET',[404]));
    const time=Date.now();
    if(fresh.due!==x.due||!isDue(fresh,time)||!device.enabled||!permitted(device,uid,hash,time)){
     await call(path,null,'DELETE',[404]);continue;
    }
    const message=reminder({...fresh,id:key},device,time);
    message.android.ttl=Math.max(1,Math.floor(message.android.ttl/1000))+'s';
    message.android.priority='high';
    message.data={kind:'studia-reminder',id:key};
    try{
     await call(msg,{message});counts.sent++;
    }catch(e){
     if(/^HTTP (429|5\d\d)$/.test(e.message)){await call(path,null,'DELETE',[404]);}
     else{await call(path,{fields:fields({status:'failed',at:time})},'PATCH');}
     throw e;
    }
    await call(path,{fields:fields({status:'sent',at:time})},'PATCH');
   }
  }catch(e){counts.errors++;console.error('Device operation failed',/^HTTP \d+$/.test(e.message)?e.message:e.name);}
 }
 return counts;
}
if(process.argv[1]&&import.meta.url===pathToFileURL(process.argv[1]).href){
 dispatch({send:process.argv.includes('--send')}).then(stats=>{console.log(new Date().toISOString(),stats);if(stats.errors)process.exitCode=1;}).catch(e=>{console.error('Dispatch failed',/^HTTP \d+$/.test(e.message)?e.message:e.name);process.exitCode=1;});
}
