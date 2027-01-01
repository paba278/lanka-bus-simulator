"""The routes. Writes src/routes.gd for the game and tools/routes.js for the signs; voices.py reads it too.
Real numbers, towns and order; the distance between halts is shortened. The shape of the roads comes from tools/roads.py."""
import json, os
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__))).replace('\\', '/')
P = ('Pettah', 'පිටකොටුව')
R = [
 dict(no='138', tag='', to='Maharagama', si='මහරගම', road='High Level Road', about='City, Nugegoda junction and paddy fields', fare=[35, 15],
  names=[P, ('Slave Island', 'කොම්පඤ්ඤ වීදිය'), ('Town Hall', 'නගර ශාලාව'), ('Thummulla', 'තුම්මුල්ල'), ('Kirulapone', 'කිරුළපන'), ('Nugegoda', 'නුගේගොඩ'), ('Delkanda', 'දෙල්කඳ'), ('Navinna', 'නාවින්න'), ('Maharagama', 'මහරගම')],
  at=[-10, 640, 1220, 1820, 2440, 3060, 3640, 4200, 4800], crossings=[360, 940, 1560, 2860, 3380, 4520], manned=[1, 4, 5], limits=[[-300, 50], [1000, 60], [2330, 50], [3500, 60], [4650, 50]],
  canal=2190, paddy=[3790, 4090], sea=[], dense=[[-300, 1000], [2330, 3500], [4650, 5200]], leafy=[[1000, 2150]], rural=[[3500, 4650]], hills=.035, marks=[['hall', 1290], ['stupa', 1990]], shrine=2075),
 dict(no='100', tag='b', to='Panadura', si='පානදුර', road='Galle Road', about='Beside the sea at Galle Face, then the busy Galle Road', fare=[35, 20],
  names=[P, ('Galle Face', 'ගාලු මුවදොර'), ('Kollupitiya', 'කොල්ලුපිටිය'), ('Bambalapitiya', 'බම්බලපිටිය'), ('Wellawatte', 'වැල්ලවත්ත'), ('Dehiwala', 'දෙහිවල'), ('Mount Lavinia', 'ගල්කිස්ස'), ('Moratuwa', 'මොරටුව'), ('Panadura', 'පානදුර')],
  at=[-10, 560, 1180, 1760, 2380, 3020, 3660, 4260, 4800], crossings=[320, 900, 1500, 2700, 3360, 4560], manned=[1, 3, 4], limits=[[-300, 50], [3700, 60], [4300, 50]],
  canal=2060, paddy=[-9999, -9998], sea=[[390, 780], [3080, 3290], [3760, 4180]], dense=[[-300, 380], [790, 3700], [4300, 5200]], leafy=[[3700, 4300]], rural=[], hills=.02, marks=[['church', 3480]], shrine=2580),
 dict(no='120', tag='d', to='Horana', si='හොරණ', road='Horana Road', about='Havelock Town, then villages and paddy fields', fare=[35, 25],
  names=[P, ('Town Hall', 'නගර ශාලාව'), ('Havelock Town', 'හැව්ලොක් නගරය'), ('Kohuwala', 'කොහුවල'), ('Boralesgamuwa', 'බොරලැස්ගමුව'), ('Piliyandala', 'පිළියන්දල'), ('Kesbewa', 'කැස්බෑව'), ('Kahathuduwa', 'කහතුඩුව'), ('Horana', 'හොරණ')],
  at=[-10, 620, 1220, 1840, 2460, 3140, 3700, 4240, 4800], crossings=[340, 940, 1560, 2620, 3420, 4520], manned=[1, 2, 4], limits=[[-300, 50], [1900, 60], [2400, 50], [2560, 70], [3090, 50], [3760, 70], [4640, 50]],
  canal=2140, paddy=[2760, 3050], sea=[], dense=[[-300, 1500], [2350, 2560], [3090, 3260], [3560, 3800], [4650, 5200]], leafy=[[1500, 2350]], rural=[[2560, 3090], [3260, 3560], [3800, 4650]], hills=.05, marks=[['hall', 700], ['stupa', 3920]], shrine=4010),
 dict(no='187', tag='c', to='Airport', si='ගුවන් තොටුපළ', road='Negombo Road', about='Over the Kelani river, churches, to Katunayake Airport', fare=[40, 25],
  names=[P, ('Peliyagoda', 'පෑලියගොඩ'), ('Wattala', 'වත්තල'), ('Mabole', 'මාබෝල'), ('Kandana', 'කඳාන'), ('Ja-Ela', 'ජා ඇල'), ('Seeduwa', 'සීදුව'), ('Katunayake', 'කටුනායක'), ('Airport', 'ගුවන් තොටුපළ')],
  at=[-10, 580, 1200, 1820, 2440, 3060, 3640, 4220, 4800], crossings=[780, 1440, 2100, 2750, 3350, 4500], manned=[1, 3, 4], limits=[[-300, 50], [650, 60], [2300, 50], [2560, 60], [3800, 70], [4650, 40]],
  canal=360, paddy=[3860, 4120], sea=[], dense=[[-300, 280], [450, 1700], [2300, 2560], [2900, 3800]], leafy=[], rural=[[1700, 2300], [2560, 2900], [3800, 5200]], hills=.03, marks=[['church', 1960], ['church', 3190], ['airport', 4880]], shrine=2280),
 dict(no='1', tag='e', to='Kandy', si='මහනුවර', road='Kandy Road', about='Long-distance bus into the hill country', fare=[100, 60],
  names=[P, ('Peliyagoda', 'පෑලියගොඩ'), ('Kiribathgoda', 'කිරිබත්ගොඩ'), ('Kadawatha', 'කඩවත'), ('Nittambuwa', 'නිට්ටඹුව'), ('Warakapola', 'වරකාපොල'), ('Kegalle', 'කෑගල්ල'), ('Peradeniya', 'පේරාදෙණිය'), ('Kandy', 'මහනුවර')],
  at=[-10, 600, 1180, 1760, 2380, 3000, 3620, 4220, 4800], crossings=[340, 900, 1480, 2640, 3300, 4480], manned=[1, 2, 5], limits=[[-300, 50], [1300, 70], [1700, 50], [1850, 70], [2300, 50], [2480, 70], [3500, 50], [3720, 40], [4150, 50]],
  canal=4080, paddy=[1950, 2230], sea=[], dense=[[-300, 1300], [1690, 1840], [2300, 2480], [3500, 3720], [4600, 5200]], leafy=[[4120, 4600]], rural=[[1300, 1690], [1840, 2300], [2480, 3500], [3720, 4060]], hills=.2, marks=[['stupa', 3160], ['temple', 4890]], shrine=2890),
 dict(no='2', tag='f', to='Matara', si='මාතර', road='Galle Road, south coast', about='Down the south coast beside the sea', fare=[110, 65],
  names=[P, ('Panadura', 'පානදුර'), ('Kalutara', 'කළුතර'), ('Aluthgama', 'අලුත්ගම'), ('Ambalangoda', 'අම්බලන්ගොඩ'), ('Hikkaduwa', 'හික්කඩුව'), ('Galle', 'ගාල්ල'), ('Weligama', 'වැලිගම'), ('Matara', 'මාතර')],
  at=[-10, 620, 1240, 1840, 2440, 3060, 3660, 4260, 4800], crossings=[340, 860, 2060, 2720, 3300, 4480], manned=[1, 2, 4], limits=[[-300, 50], [700, 70], [1140, 50], [1400, 70], [1790, 50], [1920, 70], [2990, 50], [3150, 70], [3540, 50], [3720, 70], [4200, 50], [4330, 70], [4620, 50]],
  canal=1060, paddy=[2130, 2370], sea=[[1420, 1780], [2500, 2990], [3760, 4200]], dense=[[-300, 700], [1180, 1360], [1790, 1910], [2990, 3150], [3540, 3720], [4600, 5200]], leafy=[], rural=[[700, 1180], [1360, 1790], [1910, 2990], [3150, 3540], [3720, 4600]], hills=.03, marks=[['stupa', 1310], ['mosque2', 3580]], shrine=1370),
 dict(no='EX 1-74', tag='g', to='Badulla', si='බදුල්ල', road='Southern Expressway', about='Expressway to Mattala, then Wellawaya, Ravana Falls, Ella and the hills to Badulla', fare=[450, 230],
  names=[('Makumbura', 'මාකුඹුර'), ('Mattala Interchange', 'මත්තල'), ('Thanamalwila', 'තණමල්විල'), ('Wellawaya', 'වැල්ලවාය'), ('Ella', 'ඇල්ල'), ('Kumbalwela', 'කුඹල්වෙල'), ('Demodara', 'දෙමෝදර'), ('Hali-Ela', 'හාලිඇල'), ('Badulla', 'බදුල්ල')],
  at=[-10, 3420, 4020, 4640, 5620, 6180, 6720, 7260, 7820], crossings=[250, 3740, 4460, 4820, 7480, 7640], manned=[1, 4],
  limits=[[-300, 50], [380, 40], [560, 100], [2700, 80], [2900, 60], [3080, 40], [3230, 50], [3520, 70], [3960, 50], [4090, 70], [4570, 50], [4890, 40], [7170, 50]],
  canal=4300, paddy=[3830, 3970], sea=[], dense=[[-300, 180], [3960, 4080], [4580, 4760], [5560, 5690], [7200, 7330], [7560, 8220]], leafy=[[7330, 7560]], rural=[[3240, 3960], [4080, 4580], [4760, 4920], [5690, 7200]],
  hills=.06, marks=[['falls', 5130], ['arches', 6470], ['stupa', 7730]], shrine=4735, end=8220,
  # The expressway, its toll gates, and where the road clings to a hillside: from, to, and the side that rises (-1 left).
  express=[[560, 3060]], tolls=[450, 3170], cliffs=[[4920, 5480, -1], [5750, 6070, 1], [6300, 6620, -1], [6850, 7130, 1]]),
]
for r in R:
    for k, v in dict(end=5200, express=[], tolls=[], cliffs=[]).items(): r.setdefault(k, v)

if __name__ == '__main__':
    for r in R:
        assert len(r['names']) == len(r['at']) == 9 and len(r['crossings']) == 6
        for c in r['crossings']:
            assert min(abs(c - s) for s in r['at']) > 60 and abs(c - r['canal']) > 40, (r['no'], c)
        for i in r['manned']:
            assert min([1e9] + [max(a - (r['crossings'][i] + 40), r['crossings'][i] - 20 - b) for a, b in r['sea']]) > 0, (r['no'], 'side road into the sea', i)
        for s in r['at'] + r['crossings']: assert abs(s - r['shrine']) > 45, (r['no'], 'shrine', s)
    def gd(v): return json.dumps(v, ensure_ascii=False)
    with open(ROOT + '/src/routes.gd', 'w', encoding='utf8', newline='\n') as f:
        f.write('class_name Routes\n## The routes: numbers, halts and what the country beside the road is like. Written by tools/routes.py.\n\nconst ALL := [\n' + ',\n'.join('\t' + gd({**r, 'names': [list(n) for n in r['names']]}) for r in R) + ']\n')
    open(ROOT + '/tools/routes.js', 'w', encoding='utf8').write('const ROUTES=' + json.dumps([dict(no=r['no'], to=r['to'], si=r['si'], names=r['names'], tag=r['tag']) for r in R], ensure_ascii=False) + ';\n')
    print(len(R), 'routes')
