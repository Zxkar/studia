// Compatibility entry point for older course instructions.
import {dispatch} from './dispatcher.mjs';
const stats=await dispatch({send:process.argv.includes('--send')});
console.log(stats);
if(stats.errors)process.exitCode=1;
