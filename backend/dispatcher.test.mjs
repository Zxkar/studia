import {test} from 'node:test';
import assert from 'node:assert/strict';
import {randomUUID} from 'node:crypto';
import {client,dispatch,fields} from './dispatcher.mjs';

test('verify device, deliver once, opt out and clean up',async()=>{
 const cloud=process.env.STUDIA_TEST_FIRESTORE==='1';
 const api=cloud?await client():null;
 const uid='qa-'+randomUUID();
 const base='projects/studia-planner-241011064/databases/(default)/documents/users/'+uid;
 const dev=base+'/devices/probe',task=base+'/items/deadline';
 const docs=new Map(),messages=[];
 async function transport(url,body,method,allowed){
  if(url.startsWith('https://fcm.googleapis.com/')){
   assert.equal(body.message.token,'synthetic-'+uid);
   messages.push(body.message);
   return {name:'simulated'};
  }
  if(url.endsWith(':runQuery')){
   if(cloud)return api(url,body);
   const name=body.structuredQuery.from[0].collectionId==='devices'?dev:task;
   return [{document:docs.get(name)}];
  }
  assert.ok(url.startsWith(base+'/'));
  const name=url.split('?')[0];
  if(method==='PATCH'){
   if(!docs.has(name))docs.set(name,null);
   if(cloud)return api(url,body,method,allowed);
   if(url.includes('exists=false')&&docs.get(name))return null;
   const merged=url.includes('updateMask')?docs.get(name).fields:{};
   docs.set(name,{name,fields:{...merged,...body.fields}});
  }
  if(cloud)return api(url,body,method,allowed);
  return docs.get(name);
 }
 const run=()=>dispatch({send:true,test:true,onlyUID:uid,transport});
 const device={qa:true,token:'synthetic-'+uid,requestedAt:Date.now(),uid,enabled:true,quiet:false};
 const save=(name,obj)=>transport(name,{fields:fields(obj)},'PATCH');
 try{
  await save(task,{kind:'task',due:Date.now()+600000,remind:15});
  await save(dev,device);
  assert.equal((await run()).proofs,1);
  assert.equal(messages[0].data.kind,'studia-verify');
  await save(dev,{...device,answer:'bad'});
  assert.equal((await run()).sent,0);
  await save(dev,{...device,answer:messages[0].data.nonce});
  const result=await run();
  assert.equal(result.approved,1);
  assert.equal(result.sent,1);
  assert.equal(messages[1].data.kind,'studia-reminder');
  assert.equal((await run()).duplicates,1);
  await save(dev,{...device,enabled:false});
  assert.equal((await run()).devices,0);
  assert.equal(messages.length,2);
 }finally{
  if(cloud)for(const name of docs.keys())await api(name,null,'DELETE',[404]);
 }
});
