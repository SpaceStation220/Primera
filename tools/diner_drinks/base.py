from PIL import Image

# Glass is deliberately close to the station's periwinkle glass, with reflected
# cool aqua on the front and a little rose-gold maker's mark low on the bowl.
glass=dict(k='59637b',d='737e95',b='98a9be',g='b3c9d3',i='d2e4e6',w='e9f1ec',r='b56a60',p='da9684',f='f6d9ac')
# shadow, body, reflected colour, surface, softest highlight
flavours=[
    '678fa7 87b7c8 a0ced8 b2dae3 cfedf1',
    '579593 72bcba 95cecc a4dbd3 c3e7df',
    '8c90b7 b4b8db c5c9e6 dbdcef eeeefe',
    '864821 b46826 d18a40 e1ab56 eacd8f',
    '915029 bf7931 dc9953 eab962 f2d394',
    'aa7c2d d2a93b e1c459 ebd375 f6dfa1',
    '46262a 64362b 8b4e37 a96442 cca079',
    '671c32 9f303c b74746 cb6858 de9377',
    '759235 99b649 b4cc59 c6d77f dfebb3',
    '398447 58b653 80cc6a 99d781 c2e79f',
    '523d80 715ba8 9080c4 a798d6 c5b9e8',
    '812e4b ac435b c56579 d78694 e9b2b5',
    '348353 50ac70 72c58b 8ed495 b6dfaf',
    'a5752b ce9840 ddaf56 edce7a f4df9c',
    '257b8b 37a5ab 51bfc2 8cd3cd b5e5dd',
    'a56a2e cd9238 ddaa51 f3d489 f8eab9',
    '66341f 8a4c28 ae6e3c ca8d52 e2b785',
    '538035 76a93a 9abe4b b9d96c d0e79e',
    '382831 503133 66413e 946557 b88570',
    '8f512a b87934 cc964a e2af61 f2d398',
    '8a682e b68f3c d4b74c e4d16e f0e2a4']


def paint(x,y,c):
    im.putpixel((x,y),tuple(bytes.fromhex(c))+(255,) if isinstance(c,str) else c)


def grid(x0,y0,rows,**colors):
    pal=glass|juice|colors
    for yy,row in enumerate(rows.split('/')):
        for xx,z in enumerate(row):
            if z!='.':paint(x0+xx,y0+yy,pal[z])


def dots(t,n,top,bot,cols=(14,17),colour=None):
    # A few quiet beads. Each glass starts at a different point in the release.
    for j,dx in enumerate(cols):
        age=(t+5*n+11*j)%24
        if age>12:continue
        y=bot-age*(bot-top)//12
        paint(dx,y,colour or (juice['h'] if age in (2,3,7,8,9) else juice['s']))


def stamp(x,y,dark,light,bolts=False):
    # A two-colour maker's mark. The two ports are always one pixel apart.
    grid(x-2,y,'.lll./lalal/.aaa.',l=light,a=dark)
    if bolts:
        paint(x-3,y,light);paint(x+3,y,light)


def straw(side=1,hue='554354',tip='99685d'):
    if side==1:grid(17,1,'..a/..a/.t./.a./.a./.a./a../a..',a=hue,t=tip)
    else:grid(11,1,'a../a../.t./.a./.a./.a./..a/..a',a=hue,t=tip)


def fruit(x,y,green=False):
    tone=['75843a','a6c64c','d7e892','d8dc9c'] if green else ['bb8032','dbac33','f3d366','f9e3a7']
    grid(x,y,'.aab./bchcb/bhchb/bccba/.bba.',**dict(zip('abch',tone)))


def slim():
    # Glass width 9. Right edge stays a continuous muted blue.
    grid(11,7,'..ggggb../.iissssd./ghsssssab/ihmmmmmab/ghmmmmmad/blmmmmmab/blmmmmmab/blmmmmmab/blmmmmmab/.ilmmmad./.glmmmad./.glmmmad./.glmmmad./.blmmmad./.baaaabd./..iggbd../..bdkkd..')


def fountain():
    # Same foot for the soda fountain range. Bottom at y=23.
    grid(11,5,'..ggggb../.iissssd./ghsssssab/ilmllllab/glmmmmmab/bhmmmmmab/blmmmmmab/blmmmmmab/blmmmmmab/.glmmmad./.glmmmad./.glmmmad./.blmmmad./..blmad../..baaad../...gbd.../...gbd.../.giggbbd./..dkkkd..')
    grid(12,9,'s.....l/.hllls.',h='d5d9d3')
    paint(13,15,juice['s'])


def mug(iced=False):
    # The handle sits entirely behind the glass.
    grid(17,13,'bggb./...ib/...bd/...bd/...bd/...bd/..gbd/bbbd.')
    grid(9,11,'.gggggggb./iissssssab/glmmmmmmaa/ilmmmmmmab/blmmmmmmab/blmmmmmmab/blmmmmmmab/blmmmmmmab/blmmmmmmab/blaaaaaaad/.bgggggbd./..bdkkkd..')
    grid(10,13,'ss....ss/..slls..')
    grid(10,19,'allmmmab')
    if iced:
        grid(9,4,'aa../.a../..b./..a./...a/...a/...a/...a',a='756275')
        fruit(16,8)
        grid(10,11,'.fhs../.hllss/..smls/..mal.',f='ede2bf')
    else:
        grid(16,12,'h.../.h../..h./..h./..f./..r.',h='dfc286')


def rocks():
    grid(10,9,'..gggggggb../.ibbbbbbgbd./igaaaaaaaabd/ilmmmmmmmmaa/blmmmmmmmmad/blmmmmmmmmad/blmmmmmmmmad/blmmmmmmmmad/blmmmmmmmmad/blmmmmmmmmad/blaaaaaaaabd/.giggggggbd./..ddkkkddd..')
    grid(11,10,'...bsfi../.hsgelfs./sfhh.ehl./elhb..ba./.aa...ll./....slm../.bl...maa/.l...la..',e='d1bd98')


def carbonation(n,t):
    # Five vertical tracks, staggered by product. The outside pair only travels
    # through the wide part of the glass. Two densities keep the flavour visible.
    light,soft={
        7:('e9b898','bc8a7b'),9:('f5ffd1','d6e997'),10:('e2ffd7','adf39e'),
        11:('d4c7fc','b19ee0'),12:('ffd0bf','e194a8'),13:('cdffd5','9de3b2'),
        14:('fff2bf','f6d489'),15:('ddfff3','98e8df'),20:('ffe099','84471e'),
    }[n]
    short=n in (9,10,20)
    # A 120 ms average step for drinks animated at 1.2 ds in Primera.
    fast=n in (10,20)
    step=(t if fast else t*5//6)+n*7
    span=12 if fast else 10
    bottom=20 if short else 18
    top=11 if short else 8
    # Side streams stop above the taper, behind the stationary stamp.
    for j,x in enumerate((13,14,15,16,17)):
        phase=(step+(3,8,1,6,0)[j]+(n%3 if j==2 else 0))%span
        for y in (bottom-phase,bottom-phase+span):
            if y<top or y>bottom:continue
            if not short and y>=18 and x in (13,17):continue
            if n==7 and 14<=x<=16 and 14<=y<=16:continue
            if n==11 and (x==14 and 12<=y<=14 or y==13 and x==13):continue
            if n==20 and 14<=y<=17 and x<=16:continue
            if n==10 and x==15 and y==18:continue
            paint(x,y,soft if j in (0,3) or phase==0 else light)
    # Smaller bubbles near the surface and a new bead born at the foot.
    y=top+3-(step%4)
    paint(18 if n not in (7,11,13,14) else 12, y if y<=13 else 13,soft)
    if not short:
        paint(15 if n%2 else 14,7-step%2,light)
    if n==7:
        paint(17,16-(step+1)%5,light)
        paint(14,18-step%2,soft)
    if n in (10,20):
        y=13-(step%4)
        paint(14 if n==20 else 16,y,light)
        if n==20:
            paint(17,19-(step+1)%6,light)
            paint(16,13-(step+2)%4,soft)


def charged(t):
    # The ethereal drink stores charge. A filament climbs from the base,
    # bends at the meniscus and runs down a second path. No light off the rim.
    grid(11,10,'.gggggggb./iissssssab/glmmmmmmab/blmmmmmmab/blmmmmmmab/blmmmmmmab/blmmmmmmab/blmmmmmmab/blmmmmmmab/blmmmmmmab/blaaaaaaad/.bggggggd./..bdkkkd..')
    grid(13,11,'sshhhs/hllmll/.m...m',h='cce87b')
    grid(12,18,'laaaamma/aaasssaa/.alllla.',a='558734',s='a7d34d',l='77b23f')
    # Three non-identical pulses, with a bright core and a softer green edge.
    z=t%8
    bends=((16,16,15,14,16,15,15,14),(15,14,14,15,17,16,16,17),(14,15,16,17,15,16,17,17))[t//8]
    paths=[(x,19-i) for i,x in enumerate(bends)]
    paths.insert(4,(15 if t//8==0 else 16,16))
    head=(6,8,10,12,14,0,2,4)[z]
    for i,(x,y) in enumerate(paths):
        age=head-i
        if 0<=age<=7:
            if age<=3:paint(x+1,y,'a6ea60')
            paint(x,y,('ffffba','e8ff90','ceff66','bcf261','a2df52','96ce42','8abf40','82b93e')[age])
    if 1<=z<=3:
        x=bends[-1]
        paint(x,11,'f0ff95' if z!=3 else 'ccef63')
        paint(x-1,12,'c5f956')
    if z in (4,5,6):
        paint(15,19,'d4ff6a')
        paint(16,19,'bbef4e')


def nuka(t):
    # The original has a radioactive double outline. Preserve a clear cap,
    # shoulders and the trefoil when the green pulse is at its brightest.
    q=t%12
    power=(0,0,0,0,1,2,3,3,2,2,1,0)[q]
    halo=((0,0,0,0),(96,169,66,74),(98,187,54,132),(111,221,69,178))[power]
    if power:
        grid(11,1,'..x...x../..x...x../..x...x../..x...x../.x.....x./x.......x/x.......x/x.......x/x.......x/x.......x/x.......x/x.......x/x.......x/x.......x/x.......x/x.......x/x.......x/x.......x/x.......x/x.......x/x.......x/.x.....x.',x=halo)
    grid(12,1,'..rrr../..dba../..kak../..lbk../..lak../.glla../.glmak./igmmmab/glmmmab/blmmmab/blmmmab/blmmmab/blmmmab/blmmmab/blmmmab/blmmmab/blmmmab/blmmmab/blmmmab/blmmmab/blaaaad/.gbbbd./.dkkkd.',r='ae4e40')
    grid(12,10,'cllllle/cyyeyye/cyyeyye/ceeyeee/ceeeeee/ceeyeee/ceyyyee',
                        c='8e8d50',e='413829',l='74693c',y=('dac343','e5d343','f4e849','fff05b')[power])
    grid(12,19,'bllllab/.aaaaa.',l='7f5446')
    if power:
        paint(17,8,('413829','614939','827738','a8ad42')[power])
        paint(17,18,('413829','614939','827738','a8ad42')[power])


def normal(n,t):
    if n in [1,2,3,6,9,10,20]:
        slim()
        if n==1:
            grid(12,8,'gtttttb/itttttb/gtttttb/glsssab/.lmmma.',t=(172,204,217,104))
            if 4<=t<11:paint(13+(t-4)//2,11,'c5e1e9')
            stamp(15,16,'a9665c','dfaa97',True)
        elif n==2:
            dots(t,n,9,18);stamp(15,17,'579593','a7d6cb')
        elif n==3:
            grid(11,6,'...ggib../.bgwilb../biwimabb./iglhbiim./.lmbwimm./.biglmma./..gmllab./..illma..',i='dfe4f4',w='f5f3f5')
            grid(13,16,'ohhl./ooala/..maa',o='c9cde6')
        elif n==6:
            fruit(15,6);grid(12,10,'lslm./lm...');stamp(15,16,'aa7937','eed48d')
        elif n==9:
            fruit(11,6,True);grid(15,8,'..yy./.yy../.y...',y='e9d859')
        elif n==10:
            grid(12,7,'..fgg../.fffhh./ghhlhlb/llmmmls/.llsll.',f='dce6b8')
            grid(13,17,'..sh./.llla/.aaa.')
        elif n==20:
            grid(11,9,'.lf....../ffl..l.../lf...l...',f='ecd07d')
            grid(12,14,'.aaa./alhla/.llla/.aaa.',a='87502c',l='e3a34c',h='653524')
    elif n in [4,5]:
        mug(n==5)
        if n==4:
            stamp(13,16,'995025','dca268')
            for j in range(4):
                age=(t+6)//2%12;yy=10-age+j
                if 6<=yy<=10:
                    paint(13+((j+age//2)%4//2),yy,(226,215,198,100 if j in (1,2) else 55))
        else:grid(12,16,'slm../lhsl./.ala.')
    elif n in [7,8,11,12,13,14,15,16,21]:
        fountain()
        if n!=8:straw(-1 if n in (12,15) else 1,'624c57' if n not in (11,13,16) else '45465c','ae7063')
        if n==7:
            grid(12,6,'.fhhssa/llahlas/..laa..',f='dcc49e')
            grid(13,14,'.lll./lhlhl/.aaa.',a='75432f',l='b5724b',h='583427')
        if n==8:
            grid(15,2,'...aa/..a../.aaa./ahrma/.rma.',a='702637',h='df8274',m='a33445',r='c34247')
            dots(t,n,8,16,(14,))
        if n==11:
            grid(13,12,'.a./lal/.a.',a='b7acd7',l='a491d0')
        if n==12:
            grid(16,4,'.aa./ama./a.a./a.../m...',a='8c3458',m='c66274')
        if n==13:
            grid(11,5,'.lls./glhla/.gls.',g='88bc6a',s='bad773')
        if n==14:
            grid(11,5,'.coo/c..o/..oo/..o.',o='e4a048',c='b3753f')
        if n==15:
            grid(16,4,'..r./.rrr/.rpr/..r.',r='aa4857',p='e19783')
        if n==16:
            grid(12,6,'ggfggg./fffhhhf/hfhhhhh/.ss..s.',f='e9dcb6')
            grid(13,12,'f.fff/f...f/f..ff/f...f/f.fff',f='edd08b')
        if n==21:
            grid(11,7,'sl.....lm/.sl...lm./..gmmmg..',s='b0c1c6',l='cacac7')
            grid(12,13,'i.....g/.ig..g./..bgg..',i='d4cfb0',g='d5bf7d')
    elif n==17:rocks()
    elif n==18:charged(t)
    elif n==19:nuka(t)
    if n in (7,9,10,11,12,13,14,15,20):carbonation(n,t)


def base(mask=False):
    global juice
    juice={name:(161,200,215,80) for name in 'amlsh'}
    slim()
    grid(12,8,'gtttttb/itttttb/gtttttb/glgggbb',t=(161,200,215,80))
    stamp(15,16,'a9665c','dfaa97',True)
    if mask:
        for x in range(32):
            for y in range(32):
                v=255 if y==11 or x==13 else 178 if x>=17 or y==20 else 222
                im.putpixel((x,y),(v,v,v,235) if y>=11 and 0<im.getpixel((x,y))[3]<200 else (0,0,0,0))


def render(n,t=0):
    global im,juice
    im=Image.new('RGBA',(32,32))
    if n<=21:
        juice=dict(zip('amlsh',flavours[n-1].split()))
        normal(n,t)
    else:base(n==23)
    return im
