// Cloudflare Worker. Only water geometry for the two app search radii.
export default {
 async fetch(request,env){
  const origin=env.SITE_ORIGIN || 'https://niilow1.github.io';
  if(request.method!=='GET'||request.headers.get('Origin')!==origin)return new Response(null,{status:403});
  const u=new URL(request.url);
  const [lat,lon,radius]=['lat','lon','radius'].map(k=>Number(u.searchParams.get(k)??NaN));
  if(![lat,lon,radius].every(Number.isFinite)||Math.abs(lat)>90||Math.abs(lon)>180||![3000,25000].includes(radius))return new Response(null,{status:400});
  const a=radius/110000+.002,b=a/Math.max(.01,Math.cos(lat*Math.PI/180));
  const box=[Math.max(-90,lat-a),Math.max(-180,lon-b),Math.min(90,lat+a),Math.min(180,lon+b)].map(x=>x.toFixed(5)).join(',');
  const q='[out:json][timeout:10][bbox:'+box+'];(nwr["natural"="water"];way["waterway"="river"];nwr["water"~"^(lake|reservoir|river)$"];);out geom('+box+');';
  const headers={'Access-Control-Allow-Origin':origin,'Content-Type':'application/json','Vary':'Origin'};
  for(const endpoint of ['https://overpass-api.de/api/interpreter','https://maps.mail.ru/osm/tools/overpass/api/interpreter']){
   try{
    const response=await fetch(endpoint+'?data='+encodeURIComponent(q),{headers:{'User-Agent':'NeboWeather/0.8 (github.com/Niilow1/nebo)'},signal:AbortSignal.timeout(11000)});
    if(response.ok&&response.headers.get('Content-Type')?.includes('json'))return new Response(response.body,{headers});
   }catch{}
  }
  return new Response('{}',{headers,status:502});
 }
};
