"""sheet.py: turnaround + pose sheet in the layout of the owner's prop sheets"""
import sys; from shoot import *; from PIL import ImageDraw,ImageFont,ImageFilter
D=os.environ.get('BEASTOUT','/mnt/project-files/MysticalTreeReworked/BeastKit/')
import glob; F=[f for f in glob.glob('/usr/share/fonts/**/*erif*.ttf',recursive=True) if 'Bold' not in f and 'Italic' not in f and 'Mono' not in f]; F=sorted(F,key=lambda f:'Sans' in f); font=lambda n:ImageFont.truetype(F[0],n) if F else ImageFont.load_default(n)
CFG={'RuneBear':('Rune Bear','Elite of the Enchanted Forest',[('Front',"0,6,1.25"),('Side',"90,5,.93"),('Back',"180,8,1.25"),('3/4 view',"35,9,1.15"),('Head',"32,8,2.5,0,9.8,9")],[('Rear up',"35,8,1.0@rear"),('Swipe',"55,8,.95@swipe"),('Charge',"90,5,.84@charge"),('Roar',"-40,6,1.15@roar"),('Runes and moss',"118,30,1.3,0,-1,8")],'6d4934 a0714c b18a63 342529 5a6a33 9ab35c 5fd6cc'),
 'AncientGuardian':('Ancient Guardian','Boss of the Enchanted Forest',[('Front',"0,3,1.02"),('Side',"90,3,.97"),('Back',"180,5,1.02"),('3/4 view',"32,4,.97"),('Head',"-25,-3,2.3,1,7,29")],[('Arm raised',"-30,4,.8@raise"),('Slam',"40,8,.95@slam"),('Sweep',"15,6,.95@sweep"),('Kneel',"55,8,.85@kneel"),('Seen by a player',"-28,-24,1.25,0,2,21")],'6d5039 a07d59 7f796c b1aa98 58682f 9cbc5a ffbe55')}
name=sys.argv[1]; T,sub,r1,r2,pal=CFG[name]; w,h=460,560; W,H=w*5+80,h*2+190; g=np.linspace(0,1,H)[:,None,None]; bg=(hexc('363050')*(1-g)+hexc('574b69')*g)*np.ones((H,W,1)); im=Image.fromarray((bg*255).astype('uint8')).convert('RGBA'); d=ImageDraw.Draw(im); ink=(226,214,228)
S=setup(name)
for r,row in enumerate((r1,r2)):
    for c,(lab,spec) in enumerate(row):
        a=tile(*S,name,spec,w,h,raw=True); t=Image.fromarray((np.clip(a,0,1)*255).astype('uint8'),'RGBA'); x,y=40+c*w,120+r*(h+10); al=np.asarray(t)[...,3]>128; ys,xs=np.where(al)
        if len(ys) and ys.max()<h-6: sh=Image.new('RGBA',im.size,(0,0,0,0)); ImageDraw.Draw(sh).ellipse((x+xs.min()-6,y+ys.max()-26,x+xs.max()+6,y+ys.max()+14),fill=(24,18,34,110)); im.alpha_composite(sh.filter(ImageFilter.GaussianBlur(9)))
        im.alpha_composite(t,(x,y)); d=ImageDraw.Draw(im); d.text((x+w/2,y+h-14),lab,font=font(20),fill=ink,anchor='mm')
d.text((52,36),T,font=font(44),fill=ink); d.text((54,90),sub,font=font(20),fill=(176,160,186)); tris=sum(i['tris'] for i in json.load(open(f'{WORK}/{name}.json')).values()); d.text((W-52,60),f'{tris} triangles',font=font(20),fill=(176,160,186),anchor='rm')
for i,c in enumerate(pal.split()): d.ellipse((W-620+i*52,42,W-584+i*52,78),fill='#'+c,outline=ink)
im.convert('RGB').save(f'{D}{name}_Sheet.png')
