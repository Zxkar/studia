import {test} from 'node:test';
import assert from 'node:assert/strict';
import {createHash} from 'node:crypto';
import {isDue,permitted,reminder} from './policy.mjs';
const now=Date.parse('2026-12-18T07:00:00+08:00');
const task={id:'synthetic',title:'Do not send this',kind:'task',done:false,due:now+900000,remind:15};
const device={token:'dummy',uid:'owner'};
const digest=createHash('sha256').update(device.token).digest('hex');
test('window opens on the minute and closes exactly at deadline',()=>{
 assert.equal(isDue(task,now-1),false);assert.equal(isDue(task,now),true);assert.equal(isDue(task,task.due),false);
});
test('skip completed deleted invalid and disabled',()=>{
 for(const diff of [{done:true},{deleted:true},{due:'1'},{remind:0},{kind:'note'}])assert.equal(isDue({...task,...diff},now),false);
});
test('token is bound to owner and verified digest',()=>{
 assert.equal(permitted(device,'owner',digest,now),true);
 assert.equal(permitted(device,'other',digest,now),false);
 assert.equal(permitted(device,'owner',null,now),false);
 assert.equal(permitted({...device,token:'changed'},'owner',digest,now),false);
});
test('quiet hours boundaries including opt out',()=>{
 assert.equal(permitted(device,'owner',digest,now-1),false);
 assert.equal(permitted(device,'owner',digest,now+15*3600000),false);
 assert.equal(permitted({...device,quiet:false},'owner',digest,now-1),true);
});
test('bounded TTL and no study content in notification',()=>{
 const m=reminder(task,device,now);
 assert.equal(m.android.ttl,900000);assert.equal(JSON.stringify(m).includes(task.title),false);
 assert.notEqual(m.notification.body,reminder(task,{...device,en:true},now).notification.body);
 assert.throws(()=>reminder({...task,done:true},device,now));
});
