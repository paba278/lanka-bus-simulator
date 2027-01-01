"""Makes every voice from open Sinhala voice models (Dialog Axiata / Dialog-UoM Research Lab, MPL-2.0).
Usage: python voices.py MODEL_FOLDER JOB JOBS [line ...]   MODEL_FOLDER holds m1, m2 and f1. Job JOB of JOBS makes its share.
Also: python voices.py --lines   writes src/lines.gd."""
import os, re, sys, wave
import numpy as np
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__))).replace('\\', '/')
OUT = ROOT + '/assets/voice/'
sys.path.insert(0, ROOT + '/tools')
from routes import R as ROUTES

# Voices: model, pitch (a little up or down makes another person), pace (below 1 is quicker), how raised it is.
V = dict(con=('m2', 1.05, .86, .55), pol=('m1', .90, .92, .5), drv=('m1', 1.03, .95, .3), a=('m2', .94, .88, .6), b=('m1', 1.0, .88, .6), c=('m2', .89, .92, .5), d=('m1', 1.09, .86, .6),
         w=('f1', 1.0, .9, .5), x=('f1', .92, .92, .4), y=('f1', 1.07, .88, .6),
         pw=('f1', 1.0, 1.0, .1), px=('f1', .92, 1.0, .1), py=('f1', 1.07, 1.0, .1), pb=('m1', 1.0, 1.0, .1), pc=('m2', .89, 1.0, .1), pd=('m1', 1.09, 1.0, .1))
L = dict(
 # Conductor
 con_call1=('මහරගම, මහරගම, මහරගම! නුගේගොඩ, මහරගම!', 'con'), con_call2=('හයිලෙවල් මහරගම! නුගේගොඩ, දෙල්කඳ, නාවින්න, මහරගම!', 'con'), con_call3=('එකසිය තිස් අට, මහරගම, මහරගම!', 'con'),
 con_call4=('එන්න එන්න, මහරගම යන අය එන්න!', 'con'), con_call5=('නුගේගොඩ, නුගේගොඩ, නුගේගොඩ!', 'con'),
 con_seats=('සීට් තියෙනවා, සීට් තියෙනවා! නගින්න, නගින්න!', 'con'), con_quick=('ඉක්මනට නගින්න නෝනා, ඉක්මනට!', 'con'),
 con_in1=('ඉස්සරහට යන්න, ඉස්සරහට යන්න! ඇතුළ හිස්!', 'con'), con_in2=('පොඩ්ඩක් ඇතුළට වෙන්න! දොර ළඟ ඉන්න එපා!', 'con'),
 con_right1=('රයිට් රයිට්, යමං!', 'con'), con_right2=('හරි, යං යං යං!', 'con'), con_right3=('රයිට්, හරි යන්න මල්ලි!', 'con'), con_off=('බහින අය බහින්න! ඉක්මනට බහින්න!', 'con'),
 con_fare1=('ටිකට් ගන්න, ටිකට්! මාරු සල්ලි දෙන්න!', 'con'), con_fare2=('ඉතුරු පස්සේ දෙන්නම්!', 'con'), con_fare3=('කොහෙටද? සල්ලි ගත්තද?', 'con'),
 con_move=('ඒයි ත්‍රීවීල් එක, අයින් කරපන්!', 'con'), con_move2=('අයින් වෙයන්, අයින් වෙයන්! බස් එක එනවා!', 'con'), con_race=('මල්ලි අදිමු! පිටිපස්සෙන් බස් එකක් එනවා!', 'con'), con_full=('බස් එක ෆුල්! පස්සෙ බස් එකේ එන්න!', 'con'),
 con_end=('මහරගම! අන්තිම හෝල්ට් එක! ඔක්කොම බහින්න!', 'con'), 
 con_slow=('මල්ලි, හෙමින්! මිනිස්සු බය වෙනවා!', 'con'), con_police=('මල්ලි, ඉස්සරහ පොලිසිය! හෙමින් යන්න!', 'con'), con_brake=('බ්‍රේක් ගහන්න, බ්‍රේක් ගහන්න!', 'con'),
 con_crash=('අයියෝ! ඇක්සිඩන්ට් එකක්!', 'con'), con_amb=('ඉක්මනට ඇම්බියුලන්ස් එකට කෝල් කරන්න!', 'con'), con_ok=('හැමෝම හොඳින් නේද?', 'con'),
 # Police: gruff, but no swearing
 pol_pull=('ඒයි! බස් එක පැත්තකට ගන්න! දැන්ම!', 'pol'), pol_pull2=('නවත්තන්න! නවත්තන්න බස් එක!', 'pol'), pol_hello=('මොකද මේ? බහිනවා බස් එකෙන්!', 'pol'), pol_down=('ඇහුණේ නැද්ද උඹට? බැහැපන් කිව්වම බැහැපන්!', 'pol'),
 pol_licence=('කෝ ලයිසන් එක? ඉන්ෂුවරන්ස් එකත් දීපන්! ඉක්මනට!', 'pol'), pol_speed=('උඹ හිතුවද මේක රේස් ට්‍රැක් එකක් කියලා? දඩේ ගෙවපන්!', 'pol'), pol_red=('රතු එළිය පේන්නේ නැද්ද උඹට? දඩේ ගෙවපන්!', 'pol'),
 pol_side=('මේ පාර උඹේ තාත්තගෙද, වැරදි පැත්තේ එළවන්න? දඩේ ගෙවපන්!', 'pol'), pol_signal=('මම අත දැම්මම නවත්තන්න දන්නේ නැද්ද? දඩේ ගෙවපන්!', 'pol'), pol_crash=('මොකක්ද බං මේ කරලා තියෙන්නේ? ඔක්කොම කඩලා! දඩේ ගෙවපන්!', 'pol'),
 pol_person=('මිනිහෙක්ව හැප්පුවා නේද? පොලිසියට යමු, තේරුණාද?', 'pol'), pol_vehicle=('අනුන්ගේ වාහනේ කුඩු කළා නේද? දඩේ ගෙවලා පලයන්!', 'pol'), pol_next=('ආයෙත් අහුවුණොත් උඹේ ලයිසන් එක ඉවරයි. තේරුණාද?', 'pol'),
 pol_go=('හරි, පලයන් යන්න! ආයේ මට පේන්න එපා!', 'pol'), pol_wait=('ඒයි! කොහෙද යන්නේ? නවත්තපන්!', 'pol'), pol_run=('ඒයි! නවත්තපන් බස් එක!', 'pol'), pol_run2=('පලයන්, පලයන්! ඊළඟ එකේදී අල්ලනවා උඹව!', 'pol'),
 tp_stop=('නවත්තපන්! නවත්තපන්!', 'pol'), tp_go=('යමල්ලා, යමල්ලා! ඉක්මනට!', 'pol'),
 # The driver
 drv_yes=('හරි සර්, එනවා.', 'drv'), drv_here=('මෙන්න සර්, ලයිසන් එක.', 'drv'), drv_sorry=('සමාවෙන්න සර්, මගේ වැරැද්ද.', 'drv'), drv_ok=('හරි සර්, බොහොම ස්තූතියි.', 'drv'), drv_ow=('අයියෝ!', 'drv'),
 drv_curse=('අහකට වෙයන් බං!', 'drv'), drv_curse2=('පාරෙන් අයින් වෙයන්!', 'drv'), drv_fight=('වරෙන් එහෙනම්!', 'drv'), drv_fight2=('පුළුවන් නම් ගහපන්!', 'drv'),
 # Other drivers
 dr_beat=('ඇති ඇති! ගහන්න එපා!', 'a'), dr_blind=('උඹට පාර පේන්නේ නැද්ද?', 'b'), dr_down=('බැහැපන් බස් එකෙන්!', 'a'), dr_fight=('වරෙන්, බලාගමු!', 'a'), dr_fight2=('එහෙනම් වරෙන්!', 'a'), dr_huk=('අයියෝ මගේ වාහනේ! මොකද මේ කළේ?', 'c'),
 dr_kari=('මොකද බං මේ? බැහැපන් බස් එකෙන්!', 'b'), dr_ow=('ආව්! රිදෙනවා!', 'a'), dr_pako=('උඹට එළවන්න බැරිද?', 'd'), dr_pay=('මගේ වාහනේ කුඩු කළා! සල්ලි දීපන්!', 'c'), dr_where=('කොහෙද බං ඔළුව දාගෙන එන්නේ?', 'b'),
 dr_where2=('කොහෙද යන්නේ? බලාගෙන එළවපන්!', 'd'), dr_win=('දැන් ඉගෙනගත්තද?', 'a'),
 # Rival buses and road rage
 rv_way=('පාර දීපන් බං!', 'd'), rv_pass=('ඒයි! පස්සෙන් වරෙන්!', 'd'), rv_block=('බැහැපන් බං! උඹත් එක්ක කතා කරන්න තියෙනවා!', 'a'), rv_steal=('මේකට නගින්න, මේකට නගින්න! මේක ඉක්මනට යනවා!', 'c'),
 rv_turn=('ඒයි! මේක මගේ වාරය! උඹ කොහොමද ඉස්සරහින් ගියේ?', 'a'), rv_mine=('මේ අපේ මිනිස්සු! උඹ කවුද ගන්න?', 'c'), rv_lost=('උඹ හිතුවද මාව පරද්දන්න පුළුවන් කියලා? බැහැපන්!', 'd'),
 con_turn=('මල්ලි, අරූ කියනවා එයාගේ වාරය කියලා!', 'con'), con_won=('හරි මල්ලි, අපි දිනුවා! මිනිස්සු ඔක්කොම අපිට!', 'con'),
 con_steal=('මල්ලි, අරූ අපේ මිනිස්සු ගන්නවා! අදිමු!', 'con'), con_pass=('හරි මල්ලි, දැම්මා! අරූ පස්සෙන්!', 'con'),
 # Passengers
 ps_brake=('අනේ, බ්‍රේක් ගහද්දි ටිකක් හෙමින් ගහන්න මල්ලි.', 'pc'), ps_die=('අනේ මල්ලි, අපිට ගෙදර යන්න ඕන. හෙමින් යමු.', 'pw'), ps_down=('කරුණාකරලා ටිකක් නවත්තන්න. මම මෙතනින් බහින්නම්.', 'pb'), ps_fall=('අයියෝ, මාව වැටෙනවා.', 'py'), ps_fear=('අනේ මල්ලි, හෙමින් යන්න. මට බයයි!', 'px'),
 ps_kids=('පොඩි ළමයි ඉන්නවා මල්ලි, පොඩ්ඩක් හෙමින් යන්න.', 'pw'), ps_plane=('අයියා, මේක බස් එකක්. ප්ලේන් එකක් නෙවෙයි නේ.', 'pd'), ps_race=('මල්ලි, රේස් යන්න එපා. පොඩ්ඩක් හෙමින් යමු.', 'pc'), ps_slow=('ඩ්‍රයිවර් මල්ලි, හෙමින් යමං.', 'pb'), pas_slow=('කරුණාකරලා ටිකක් හෙමින් යන්න.', 'px'), slow=('හෙමින් යන්න මල්ලි.', 'py'),
 careful=('පරිස්සමෙන් යමු මල්ලි.', 'pc'), inside=('ඇතුළට යන්න! ඉස්සරහට යන්න!', 'con'), late=('පරක්කුයි නේද? ඉක්මනට යමු.', 'd'), stop=('බහිනවා! බස් එක නවත්තන්න!', 'w'), thanks=('බොහොම ස්තූතියි.', 'x'),
 # People on the street
 sc_balla=('හෙමින් පලයන් බං!', 'c'), sc_bus=('මේ බස්කාරයන්ට පිස්සු!', 'x'), sc_father=('පාර උඹේ තාත්තගෙද?', 'a'), sc_god=('බුදු අම්මෝ!', 'y'), sc_huk=('අහකට ගනින් බස් එක!', 'd'), sc_huk2=('ඒයි! බලාගෙන එළවපන්!', 'c'),
 sc_jump=('පනින්න, පනින්න! බස් එක එනවා!', 'b'), sc_kari=('පාරෙන් අයින් වෙයන්!', 'a'), sc_kill=('මිනිස්සු මරන්නද යන්නේ?', 'b'), sc_licence=('උඹට ලයිසන් දුන්නේ කවුද?', 'c'), sc_look=('හලෝ! බලාගෙන එළවන්න!', 'a'), sc_mad=('පිස්සුද බං උඹට?', 'd'),
 sc_near=('අයියෝ! ඇඟේ හැප්පෙනවා!', 'w'), sc_pako=('මිනිස්සු පේන්නේ නැද්ද?', 'b'), sc_pal=('පලයන් යන්න!', 'c'), sc_piss=('උඹට පිස්සුද?', 'd'), sc_slow=('අනේ, හෙමින් යන්නකෝ!', 'x'), sc_vesi=('නවත්තපන් බස් එක!', 'a'),
 sc_w_huk=('බස් එකක්ද මේක?', 'w'), sc_w_kids=('ළමයි ඉන්නවා පේන්නේ නැද්ද?', 'y'), sc_w_mad=('ඔයාට ඇස් නැද්ද?', 'x'), sc_what=('මොකක්ද මේ කරන්නේ?', 'b'),
 sc_where=('කොහෙද හුත්තෝ යන්නේ?', 'a'), sc_where2=('කොහෙද මේ යන්නේ?', 'b'), sc_where3=('ඒයි! කොහෙද හුත්තෝ යන්නේ?', 'c'), sc_where4=('කොහෙද යන්නේ මෙච්චර හයියෙන්?', 'd'), sc_where5=('කොහෙද බං යන්නේ?', 'a'),
 sc_where_w=('කොහෙද යන්නේ? ඇස් පේන්නේ නැද්ද?', 'w'), sc_where_w2=('අයියෝ! කොහෙද මේ යන්නේ?', 'y'),
 # After an accident
 by_blood=('අයියෝ ලේ! ලේ ගලනවා!', 'w'), by_fight=('ගහපන්, ගහපන්!', 'd'), by_hit=('අම්මෝ! බස් එකට කෙනෙක් යට වුණා!', 'x'), by_hit2=('අයියෝ! මිනිහෙක්ව හැප්පුවා!', 'b'), by_mad=('ඇස් පේන්නේ නැද්ද? බලාගෙන එළවන්න!', 'c'), by_mad2=('මොකද මේ කරන්නේ? පිස්සුද?', 'a'),
 by_police=('පොලිසියට කෝල් කරන්න!', 'b'), by_run=('දුවන්න, දුවන්න!', 'd'), by_scream=('අයියෝ!', 'y'), by_stop=('රණ්ඩු වෙන්න එපා!', 'x'), ow_help=('කවුරුහරි උදව් කරන්න!', 'b'), ow_leg=('අම්මේ! මගේ කකුල!', 'a'), ow_w=('අම්මේ! රිදෙනවා!', 'w'))
SPOKEN = {'100': 'සියයේ', '120': 'එකසිය විස්සේ', '187': 'එකසිය අසූ හතේ', '1': 'එක', '2': 'දෙක', 'EX 1-74': 'හයිවේ'}
for r in ROUTES:
    t, S = r['tag'], [n[1] for n in r['names']]
    for i in range(1, 9): L[f'con_halt_{t}{i}'] = (f'{S[i]}! {S[i]} හෝල්ට් එක! බහින අය ඉස්සරහට එන්න!', 'con')
    if t:
        L[f'con_call{t}1'] = (f'{S[8]}, {S[8]}, {S[8]}! {S[5]}, {S[8]}!', 'con')
        L[f'con_call{t}2'] = (f'{S[3]}, {S[5]}, {S[7]}, {S[8]}!', 'con')
        L[f'con_call{t}3'] = (f"{SPOKEN[r['no']]} බස් එක, {S[8]}, {S[8]}!", 'con')
        L[f'con_call{t}4'] = (f'එන්න එන්න, {S[8]} යන අය එන්න!', 'con')
        L[f'con_end{t}'] = (f'{S[8]}! අන්තිම හෝල්ට් එක! ඔක්කොම බහින්න!', 'con')
L['con_toll'] = ('මල්ලි, ටෝල් ගේට් එක! නවත්තලා ටිකට් එක ගන්න.', 'con')
L['con_toll2'] = ('මල්ලි, ටෝල් එකේ සල්ලි ගෙවන්න. නවත්තන්න.', 'con')
L['con_high'] = ('හයිවේ එකට ආවා! ඔක්කොම වාඩි වෙන්න, සීට් බෙල්ට් දාගන්න!', 'con')
L['con_ella'] = ('මෙන්න රාවණා ඇල්ල! වම් පැත්ත බලන්න!', 'con')
L['con_bends'] = ('මල්ලි, කන්ද පාර. වංගු තියෙනවා, හෙමින් යමු.', 'con')
L['con_checker'] = ('මල්ලි, චෙකර්ලා නැග්ගා! ටිකට් පෙන්නන්න, ටිකට්!', 'con')
L['con_log'] = ('මල්ලි, කාල පාලක ළඟ නවත්තන්න! ලොග් ෂීට් එක දෙන්න!', 'con')
L['con_pray'] = ('මල්ලි, පඬුරක් දාලා යමු. බුදු සරණයි!', 'con')
L['con_hail'] = ('මල්ලි, ඉස්සරහ කෙනෙක් අත දානවා! ගන්නද?', 'con')
L.update(ps_hurry=('අපිට හදිස්සියක් නෑ මල්ලි, හෙමින් යමු.', 'pd'), ps_old=('වයසක අය ඉන්නවා, ටිකක් බලලා යන්න.', 'px'), ps_time=('පරක්කු වුණාට කමක් නෑ, පරිස්සමෙන් යමු.', 'pb'),
 # People on the street who do not swear.
 sc_w_see=('අනේ, ටිකක් බලලා යන්න!', 'w'), sc_w_slow=('හෙමින් යන්න, ළමයි ඉන්නවා!', 'y'), sc_w_road=('පරිස්සමෙන් එළවන්න අයියේ!', 'x'), sc_w_fear=('අම්මෝ, බය වුණා!', 'w'),
 sc_m_slow=('මල්ලි, හෙමින් යන්න!', 'b'), sc_m_see=('පාර බලාගෙන යන්න මල්ලි!', 'd'), sc_m_road=('ඔහොම යන්න එපා, මිනිස්සු ඉන්නවා!', 'c'))
# Two bus drivers talking through the window.
L.update(drv_hi=('කොහොමද මචං? වැඩේ හොඳටම යනවද?', 'drv'), drv_hi2=('මචං, ඉස්සරහ පාර කොහොමද?', 'drv'), drv_calm=('හරි හරි මචං, තරහ වෙන්න එපා. සමාවෙන්න.', 'drv'),
 drv_let=('මචං, මේ මගේ වාරය. පොඩ්ඩක් ඉඳලා වරෙන්.', 'drv'), drv_scold=('උඹ කොහොමද බං එළවන්නේ? පාර උඹේ තාත්තගෙද?', 'drv'), drv_scold2=('ඇයි බං උඹ මගේ මිනිස්සු ගන්නේ? ලැජ්ජ නැද්ද?', 'drv'), drv_dare=('පුළුවන් නම් බැහැපන් බං! බලාගමු!', 'drv'),
 rv_hi=('හොඳයි මචං! සෙනඟ නම් හොඳටම ඉන්නවා.', 'pb'), rv_hi2=('ඔහේ දුවනවා මචං. ඩීසල් ගාණත් එක්ක මොනවා කරන්නද!', 'pc'), rv_cops=('ඉස්සරහ පොලිසිය ඉන්නවා මචං, හෙමින් පලයන්!', 'pd'), rv_clear=('පාර හොඳයි මචං, පොලිසිය නෑ. පරිස්සමෙන් පලයන්!', 'pd'),
 rv_yes=('හරි මචං, උඹ පලයන්. මම පස්සෙන් එන්නම්.', 'pb'), rv_no=('බෑ බං! මටත් සල්ලි හොයන්න ඕනේ!', 'c'), rv_fine=('හරි හරි, කමක් නෑ මචං. පලයන්.', 'pc'), rv_busy=('මට කතා කරන්න වෙලාවක් නෑ! පලයන් යන්න!', 'd'),
 rv_mouth=('උඹ කවුද මට කියන්න? කට වහගෙන පලයන්!', 'a'), rv_mouth2=('ඒයි! මාත් එක්ක සෙල්ලම් කරන්න එපා!', 'c'), rv_down=('එහෙනම් ඉඳපන්, මම බහිනවා!', 'a'), rv_dare=('හරි, වරෙන්! අද උඹට පාඩමක් උගන්නනවා!', 'd'))
L.update(
 # An easy-going officer
 pol_f_hello=('මල්ලි, පොඩ්ඩක් බහින්න.', 'pol'), pol_f_lic=('ලයිසන් එකයි ඉන්ෂුවරන්ස් එකයි පෙන්නන්න.', 'pol'), pol_f_why=('ඇයි මල්ලි මෙච්චර හදිස්සි? පාරේ මිනිස්සු ඉන්නවා.', 'pol'),
 pol_f_warn=('හරි, මේ පාර සමාව දෙනවා. ආයෙත් මෙහෙම කරන්න එපා.', 'pol'), pol_f_half=('ඇත්ත කියපු නිසා දඩේ අඩු කරනවා.', 'pol'), pol_f_go=('හරි, පරිස්සමෙන් යන්න.', 'pol'),
 # One who would rather be paid, one who is tired of it all, and what they answer
 pol_hint=('දඩේ ලියන්නද? නැත්නම් මොකක් හරි කරමුද?', 'pol'), pol_take=('හරි හරි, කවුරුත් දැක්කේ නෑ. ඉක්මනට යන්න.', 'pol'), pol_bribe=('මට අල්ලස් දෙන්න හදනවද? දැන් දඩේ දෙගුණයි!', 'pol'),
 pol_argue=('මාත් එක්ක වාද කරන්න එපා! දඩේ වැඩි කරනවා!', 'pol'), pol_argue2=('හරි, ඒකත් ඇත්ත වෙන්න පුළුවන්. මේ පාර යන්න.', 'pol'), pol_no=('බෑ බෑ, නීතිය නීතිය. දඩේ ගෙවන්න.', 'pol'),
 pol_ticket=('මෙන්න දඩ කොළේ. දවස් දාහතරක් ඇතුළත ගෙවන්න.', 'pol'), pol_window=('බහින්න ඕනේ නෑ. ලයිසන් එක දෙන්න.', 'pol'), pol_again=('ආයෙත් ඔයාද? අද කී පාරක්ද මේ?', 'pol'),
 pol_halt=('හෝල්ට් එකක් නැති තැන සෙනඟ ගන්න එපා! දඩේ ගෙවන්න!', 'pol'), pol_toll=('ටෝල් එකට ගෙවන්නේ නැතුව යනවද? දඩේ ගෙවන්න!', 'pol'), pol_flee=('කලින් නවත්තන්නේ නැතුව ගියේ ඔයා නේද? දඩේ දෙගුණයි!', 'pol'),
 # Checks on the road
 pol_check=('පේපර්ස් චෙක් කරනවා. ලයිසන් එකයි පර්මිට් එකයි දෙන්න.', 'pol'), pol_paper=('මේ දුම් සහතිකේ කල් ඉකුත් වෙලානේ!', 'pol'), pol_ok=('ඔක්කොම හරි. යන්න පුළුවන්.', 'pol'),
 pol_breath=('මේකට පිඹින්න. බීලද එළවන්නේ?', 'pol'), pol_breath2=('තව ටිකක් හයියෙන් පිඹින්න!', 'pol'), pol_clean=('හරි, බීලා නෑ. යන්න.', 'pol'),
 pol_board=('කොන්දොස්තර ෆුට්බෝඩ් එකේ එල්ලිලා යනවා නේද? ඒක තහනම්!', 'pol'), pol_wave=('යන්න යන්න, නවත්තන්න එපා!', 'pol'),
 pol_lift=('මල්ලි, මාවත් ඊළඟ හෝල්ට් එකට දාන්න.', 'pol'), pol_lift2=('බොහොම ස්තූතියි මල්ලි!', 'pol'), pol_block=('අන්න අර බස් එක! නවත්තන්න, නවත්තන්න!', 'pol'),
 drv_plead=('අනේ සර්, මේ පාර විතරක් සමාව දෙන්න.', 'drv'), drv_argue=('මගේ වැරැද්දක් නෑ සර්!', 'drv'), drv_tea=('සර්, තේ එකක් බොන්න මේක තියාගන්න.', 'drv'), drv_sure=('හරි සර්, නගින්න.', 'drv'), drv_blow=('හරි සර්. මම බොන්නේ නෑ.', 'drv'),
 con_vip=('මල්ලි, වී අයි පී එකක් එනවා! වම් පැත්තට ගන්න!', 'con'), con_lift=('සර් නගිනවා මල්ලි, දොර අරින්න!', 'con'))
# A real conductor on a real bus, recorded by "edranil" (freesound.org, CC0). Cut by tools/real_voices.py, never made here.
_IN, _MID = 'ඉස්සරහට යන්න, දෙපැත්තට වෙන්න! මැද්දේ තව ඉඩ තියෙනවා, යන්න යන්න!', 'මැද්දේ තව ඉඩ තියෙනවා, යන්න යන්න!'
REAL = dict(con_real1=_IN, con_real2=_IN, con_real3=_MID, con_real4=_MID, con_real5=_IN, con_real6=_IN, con_real7=_IN, con_real_kadawatha='කඩවත, කඩවත!', con_real_money='සල්ලි දෙන්න, සල්ලි!')
for k in REAL: L[k] = (REAL[k], 'con')
for k in [k for k in L if k.startswith('drv_')]: L[k + '_w'] = (L[k][0], 'x')

BAD = ('හුත්ත', 'හුක', 'පක', 'කැරි', 'වේසි')
WHO = [('pol_', 'Officer'), ('tp_', 'Traffic police'), ('drv_', 'You'), ('con_', 'Conductor'), ('ps_', 'Passenger'), ('pas_', 'Passenger'), ('sc_', ''), ('by_', ''), ('ow_', ''), ('rv_', 'Other driver'), ('dr_', 'Driver')]


def lines():
    o = 'class_name Lines\n## What every voice says, for the subtitles. Written by tools/voices.py.\n\nconst TEXT := {\n' + ''.join(f'\t"{k}": "{L[k][0]}",\n' for k in sorted(L)) + '}\n'
    o += '## Lines with swearing, which the menu can switch off.\nconst RUDE := ' + str([k for k in sorted(L) if any(b in L[k][0] for b in BAD)]).replace("'", '"') + '\nconst WHO := {' + ', '.join('"%s": "%s"' % w for w in WHO) + '}\n\n'
    o += 'static func who(n: String) -> String:\n\tfor k in WHO: if n.begins_with(k): return WHO[k]\n\treturn "Conductor"\n'
    open(ROOT + '/src/lines.gd', 'w', encoding='utf8', newline='\n').write(o); print(len(L), 'lines')


def finish(x, rate, pitch, up):
    """Clean speech: rumble out, a little presence, light compression as when a voice is raised. No distortion."""
    n = int(len(x) / pitch); x = np.interp(np.linspace(0, len(x) - 1, n), np.arange(len(x)), x)
    f = np.fft.rfft(x); q = np.maximum(np.fft.rfftfreq(len(x), 1 / rate), 1)
    f *= 1 / (1 + (95 / q) ** 4) * (1 + .7 * up * np.exp(-(np.log(q / 2600) / .6) ** 2)); x = np.fft.irfft(f, len(x))
    w = int(rate * .03); e = np.sqrt(np.convolve(x * x, np.ones(w) / w, 'same')) + 1e-5; ref = np.percentile(e, 90)
    x = x * np.clip((e / ref), .02, None) ** (-.35 * np.clip(e / ref * 6, 0, 1))
    on = np.flatnonzero(abs(x) > .03 * abs(x).max()); x = x[max(0, on[0] - 400):on[-1] + 1600]
    m = len(x); x = x * np.minimum(1, np.minimum(np.arange(m) / 100, (m - np.arange(m)) / 900))
    # Everybody equally loud, peaks kept below full.
    a = abs(x); r = np.sqrt((x[a > .1 * a.max()] ** 2).mean()); return np.clip(x / r * .2, -.97, .97) if a.max() / r * .2 < 1.15 else x / a.max() * .97


def main():
    folder, job, jobs = sys.argv[1], int(sys.argv[2]), int(sys.argv[3]); ks = sys.argv[4:] or sorted(L, key=lambda k: V[L[k][1]][0]); ks = ks[job::jobs] if jobs > 1 else ks
    import torch; torch.set_num_threads(2)
    from TTS.tts.configs.vits_config import VitsConfig
    from TTS.tts.models.vits import Vits
    sys.path.insert(0, folder + '/m2'); from romanizer import sinhala_to_roman
    have = {}
    for k in ks:
        t, who = L[k]; model, pitch, pace, up = V[who]
        if model not in have:
            c = VitsConfig(); c.load_json([f'{folder}/{model}/{f}' for f in os.listdir(f'{folder}/{model}') if f.endswith('config.json')][0]); v = Vits.init_from_config(c)
            # Only tensors are read from the file, never code.
            v.load_state_dict(torch.load(f'{folder}/{model}/model.pth', map_location='cpu', weights_only=True)['model'], strict=False); v.eval(); v.disc = None; have = {model: (v, c)}
        v, c = have[model]; torch.manual_seed(sum(map(ord, k))); v.length_scale = pace * pitch; v.inference_noise_scale = .6; v.inference_noise_scale_dp = .7
        ids = torch.tensor([v.tokenizer.text_to_ids(sinhala_to_roman(t.replace('!', '!') + ('' if t[-1] in '.!?' else '.')))])
        with torch.no_grad(): x = v.inference(ids)['model_outputs'].squeeze().numpy().astype(float)
        rate = c.audio['sample_rate']; x = finish(x, rate, pitch, up)
        with wave.open(OUT + k + '.wav', 'wb') as w: w.setnchannels(1); w.setsampwidth(2); w.setframerate(rate); w.writeframes((x * 32767).astype('<i2').tobytes())
        i = int(np.argmax(np.convolve(x * x, np.ones(2000), 'same'))); s = x[max(0, i - 1200):i + 1200]; ac = np.correlate(s, s, 'full')[len(s) - 1:]; lo, hi = int(rate / 400), int(rate / 70); print(f'{k} {len(x) / rate:.1f}s {rate / (lo + int(np.argmax(ac[lo:hi]))):.0f}Hz {len(t) / (len(x) / rate):.0f}ch/s', flush=True)


if __name__ == '__main__': lines() if sys.argv[1] == '--lines' else main()
