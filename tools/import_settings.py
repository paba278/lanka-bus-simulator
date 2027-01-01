# Sets GPU compression and mipmaps on every 3D texture (run after adding images, then re-import).
import glob,re
for f in glob.glob('D:/IOT/lanka-bus-godot/assets/**/*.import',recursive=True):
    if not re.search(r'\.(jpg|png|hdr)\.import$',f): continue
    s=open(f,encoding='utf8').read(); n=bool(re.search(r'_(n|normal)\.(jpg|png)\.import$',f)); sky='.hdr' in f
    for k,v in {'compress/mode':'2','compress/high_quality':'true' if sky else 'false','mipmaps/generate':'false' if sky else 'true','compress/normal_map':'1' if n else '2','detect_3d/compress_to':'0'}.items(): s=re.sub(r'(?m)^'+re.escape(k)+'=.*$',f'{k}={v}',s)
    open(f,'w',encoding='utf8').write(s)
