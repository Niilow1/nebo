const prefix='nebo:'+self.registration.scope+':';
const current=prefix+'__VERSION__';
const files=__FILES__;
const url=name=>new URL(name,self.registration.scope).href;
const shell=new Set(files.map(url));
self.addEventListener('install',event=>event.waitUntil((async()=>{
 const cache=await caches.open(current);
 for(let i=0;i<files.length;i+=8){
   await cache.addAll(files.slice(i,i+8).map(name=>new Request(url(name),{cache:'reload'})));
 }
})()));
self.addEventListener('activate',event=>event.waitUntil((async()=>{
 for(const key of await caches.keys()){
   if(key.startsWith(prefix)&&key!==current)await caches.delete(key);
 }
 await self.clients.claim();
})()));
self.addEventListener('fetch',event=>{
 const req=event.request;
 if(req.method!=='GET'||!req.url.startsWith(self.registration.scope))return;
 const target=new URL(req.url);
 target.search='';
 const key=req.mode==='navigate'?url('index.html'):target.href;
 if(shell.has(key))event.respondWith(caches.open(current).then(async cache=>(await cache.match(key))||fetch(req)));
});
