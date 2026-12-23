import {createRequire} from 'node:module';
import {join} from 'node:path';
import {readFileSync} from 'node:fs';
const auth=createRequire(import.meta.url)(join(process.env.APPDATA,'npm','node_modules','firebase-tools','lib','auth.js'));
const token=(await auth.getAccessToken(auth.getGlobalDefaultAccount().tokens.refresh_token,['https://www.googleapis.com/auth/cloud-platform'])).access_token;
const root='https://firebaserules.googleapis.com/v1/projects/studia-planner-241011064';
async function api(url,body){
 const r=await fetch(url,{method:body?'POST':'GET',headers:{Authorization:'Bearer '+token,'Content-Type':'application/json'},body:body?JSON.stringify(body):undefined});
 const result=await r.json();
 if(!r.ok)throw Error(r.status+' '+result.error.message.slice(0,350));
 return result;
}
const release=await api(root+'/releases/cloud.firestore');
const {source}=await api('https://firebaserules.googleapis.com/v1/'+release.rulesetName);
console.log('Published rules match local:',source.files[0].content.replaceAll('\r','').trim()===readFileSync(new URL('../firestore.rules',import.meta.url),'utf8').replaceAll('\r','').trim());
const cases=[['anonymous',null,'items','DENY'],['owner','qa-studia','items','ALLOW'],['other','qa-other','items','DENY'],['device','qa-studia','devices','ALLOW'],['proof','qa-studia','approvedDevices','DENY'],['dispatch','qa-studia','dispatch','DENY']];
const testSuite={testCases:cases.map(([,uid,collection,expectation])=>({expectation,request:{method:'get',path:'/databases/(default)/documents/users/qa-studia/'+collection+'/planner',...(uid?{auth:{uid,token:{sub:uid}}}:{})}}))};
const result=await api(root+':test',{source,testSuite});
for(const [i,r] of (result.testResults||[]).entries())console.log(cases[i][0],cases[i][3],r.state);
if(result.testResults?.length!==cases.length||result.testResults.some(r=>r.state!=='SUCCESS')){console.log(JSON.stringify(result.issues));process.exitCode=1}
