import json,sys
j=json.load(open(sys.argv[1],encoding='utf8'));r=j['routes'][0]
print(r['distance'],len(r['geometry']['coordinates']))
d=0
for l in r['legs']:
  for s in l['steps']:
    if s['distance']>1500: print(round(d/1000,1),round(s['distance']/1000,1),s['name'],s.get('ref'),s['maneuver']['location'])
    d+=s['distance']
