"""Real road line through the halts of each route, from the public OpenStreetMap router. Heights from open SRTM data come later."""
import json,urllib.request,os,math,sys
from concurrent.futures import ThreadPoolExecutor
H={
'138':[(79.8527,6.9338),(79.8487,6.9240),(79.8636,6.9155),(79.8602,6.8968),(79.8767,6.8785),(79.8893,6.8720),(79.9035,6.8638),(79.9155,6.8562),(79.9265,6.8480)],
'100':[(79.8527,6.9338),(79.8450,6.9240),(79.8483,6.9110),(79.8546,6.8935),(79.8600,6.8745),(79.8654,6.8510),(79.8680,6.8320),(79.8815,6.7735),(79.9040,6.7115)],
'120':[(79.8527,6.9338),(79.8636,6.9155),(79.8650,6.8850),(79.8850,6.8665),(79.9005,6.8400),(79.9220,6.8018),(79.9385,6.7960),(79.9770,6.7840),(80.0626,6.7159)],
'187':[(79.8527,6.9338),(79.8770,6.9600),(79.8915,6.9895),(79.8935,7.0040),(79.8965,7.0480),(79.8920,7.0750),(79.8800,7.1250),(79.8800,7.1660),(79.8842,7.1753)],
'1':[(79.8527,6.9338),(79.8770,6.9600),(79.9275,6.9785),(79.9505,7.0010),(80.0960,7.1440),(80.1960,7.2270),(80.3464,7.2513),(80.5930,7.2690),(80.6330,7.2925)],
'2':[(79.8527,6.9338),(79.9040,6.7115),(79.9600,6.5840),(79.9990,6.4350),(80.0540,6.2355),(80.1020,6.1390),(80.2170,6.0330),(80.4290,5.9735),(80.5430,5.9480)],
'EX':[(79.9715,6.8412),(81.08543,6.289275),(81.1309,6.4360),(81.1020,6.7370),(81.0470,6.8720),(81.0432,6.8881),(81.0560,6.9010),(81.0315,6.9554),(81.0550,6.9895)]}
def get(k):
    p=H[k]; u='https://router.project-osrm.org/route/v1/driving/'+';'.join('%.5f,%.5f'%q for q in p)+'?overview=full&geometries=geojson&steps=false&annotations=false'
    if not os.path.exists('r_%s.json'%k):
        d=urllib.request.urlopen(urllib.request.Request(u,headers={'User-Agent':'route-tool/1.0'}),timeout=40).read(); open('r_%s.json'%k,'wb').write(d)
    return k,json.load(open('r_%s.json'%k,encoding='utf8'))
def km(a,b): return math.hypot((a[0]-b[0])*110.6*math.cos(math.radians(6.8)),(a[1]-b[1])*110.6)
with ThreadPoolExecutor(2) as ex:
    for k,j in ex.map(get,H):
        r=j['routes'][0]
        print(k,round(r['distance']/1000,1),len(r['geometry']['coordinates']),[(round(l['distance']/1000,1),round(l['distance']/1000/max(.01,km(H[k][i],H[k][i+1])),2)) for i,l in enumerate(r['legs'])],'snap m',[round(w['distance']) for w in j['waypoints']])
j=json.load(open('ne.json',encoding='utf8'))
f=[q for q in j['features'] if q['properties'].get('ADM0_A3')=='LKA'][0]
P=f['geometry']['coordinates']; P=P if f['geometry']['type']=='MultiPolygon' else [P]
print('island',[len(q[0]) for q in P]); json.dump([q[0] for q in P],open('lk.json','w'))
