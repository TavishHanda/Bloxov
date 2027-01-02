// node cdp.js <url> <slowdown> <seconds> <log> [chrome flags...]   runs a page in a real Chrome and keeps its console
const {spawn}=require('child_process'),fs=require('fs');const[,,url,slow,secs,log,...flags]=process.argv;
const port=9300+Math.floor(Math.random()*500),dir=__dirname+'/chrome-'+port;
const c=spawn('C:/Program Files/Google/Chrome/Application/chrome.exe',['--headless=new','--remote-debugging-port='+port,'--user-data-dir='+dir,'--no-first-run','--mute-audio','--window-size='+(process.env.WIN||'1920,1080'),'--disable-gpu-vsync','--disable-frame-rate-limit','--autoplay-policy=no-user-gesture-required','--disable-background-timer-throttling','--disable-renderer-backgrounding',...flags,'about:blank'],{stdio:'ignore'});
const out=fs.createWriteStream(log);const say=s=>{out.write(s+'\n');if(/RESULT|GPU|SCRIPT ERROR|Parse/.test(s))console.log(s.slice(0,400))};
const end=()=>{c.kill();setTimeout(()=>{try{fs.rmSync(dir,{recursive:true,force:true,maxRetries:5,retryDelay:300})}catch{}process.exit()},800)};
(async()=>{let t;for(let i=0;i<50&&!t;i++){await new Promise(r=>setTimeout(r,200));try{t=(await(await fetch(`http://127.0.0.1:${port}/json`)).json()).find(x=>x.type==='page')}catch{}}
const ws=new WebSocket(t.webSocketDebuggerUrl);let id=0;const send=(method,params={})=>ws.send(JSON.stringify({id:++id,method,params}));
ws.onmessage=e=>{const m=JSON.parse(e.data);if(m.method==='Runtime.consoleAPICalled'){const s=m.params.args.map(a=>a.value??a.description).join(' ');say(s);if(/^SLOW/.test(s))send('Emulation.setCPUThrottlingRate',{rate:+slow});if(/BENCH DONE/.test(s))end()}
 if(m.method==='Runtime.exceptionThrown')say('EXC '+(m.params.exceptionDetails.exception?.description||m.params.exceptionDetails.text))};
ws.onopen=()=>{send('Runtime.enable');send('Page.enable');send('Page.navigate',{url})};setTimeout(()=>{console.log('timed out');end()},secs*1000)})();
