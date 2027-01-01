// Renders textures.html in headless Chrome, which shapes Sinhala and Tamil text properly.
import {createRequire} from 'node:module'; import {pathToFileURL} from 'node:url'; import {writeFileSync,existsSync} from 'node:fs';
const req=createRequire('D:/IOT/sri-lanka-bus-simulator/package.json'); const m=await import(pathToFileURL(req.resolve('puppeteer-core'))); const pp=m.default??m;
const exe=["C:/Program Files/Google/Chrome/Application/chrome.exe","C:/Program Files (x86)/Microsoft/Edge/Application/msedge.exe"].find(existsSync);
const b=await pp.launch({executablePath:exe,headless:true}); try{const p=await b.newPage();p.on('pageerror',e=>console.log('ERR',e.message));await p.goto(pathToFileURL('D:/IOT/lanka-bus-godot/tools/textures.html').href);
const names=await p.evaluate(()=>Object.keys(window.out));const only=process.argv.slice(2);for(const n of names){if(only.length&&!only.some(o=>n==o||(o.endsWith('*')&&n.startsWith(o.slice(0,-1)))))continue;const d=await p.evaluate(n=>window.out[n],n);writeFileSync(`D:/IOT/lanka-bus-godot/assets/gen/${n}.png`,Buffer.from(d.split(',')[1],'base64'))}console.log(names.length)}finally{await b.close()}
