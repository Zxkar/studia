import {dispatch} from './dispatcher.mjs';
import {setTimeout as delay} from 'node:timers/promises';
const qa=process.argv.includes('--qa');
for (;;) {
 const start=Date.now();
 try {
  const status=await dispatch({send:true,test:qa});
  console.log(new Date().toISOString(),JSON.stringify(status));
 } catch(e){console.error('Dispatcher unavailable',/^HTTP \d+$/.test(e.message)?e.message:e.name);}
 await delay(Math.max(1000,(qa?15000:60000)-(Date.now()-start)));
}
