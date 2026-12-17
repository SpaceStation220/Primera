from PIL import Image

# Shadow, base, left bounce, surface, highlight
spec=[
    (5,'bananashake','b38138 e7bc59 efce71 f3df96 f7eac3'),
    (7,'berry_blast','613762 895194 a36eaa c087bc e2adcf'),
    (12,'cafe_latte','774528 a86a37 ce9058 eac08d f5e3bb'),
    (13,'caramelshake','975029 cb7837 e49953 eeb271 f1d399'),
    (15,'cherryshake','96334d c44a60 e27582 f1a4a4 f4cebd'),
    (16,'chocolate_milk','543124 75452e 995f40 b7805c e4b690'),
    (17,'choccyshake','573023 885137 a56947 c3916d e4c09a'),
    (22,'funky_monkey','59301e 844926 a36234 d19954 edcb8b'),
    (23,'gibbfloats','72233b a53944 c34b48 de7958 e4b080'),
    (24,'glace','724424 a46434 c8874c e3ae72 f2d39d'),
    (26,'hot_coco','321f21 512d24 734831 a6734d d29c69'),
    (28,'icecoffee','623821 965934 ba7a42 d7a460 e8c88c'),
    (32,'italian_coco','472829 66392b 89513b b77d4e e0ac70'),
    (37,'mokko','442524 6e3826 9a5832 c6894b e8bd84'),
    (40,'pumpkin_latte','9e4923 d5792d e79b43 f3bf71 f4dba4'),
    (48,'soy_latte','8e703d baa168 d0b579 e2d098 f1e5c4'),
    (50,'strawberry_banana','ae5150 dc7c7b e9968a f4b2a1 f5d3b1'),
    (51,'strawberryshake','af4e5e db6975 ed8991 f2afac f5d2c0'),
    (57,'vanilla_dream','a48c70 d0bc9f e1cfb1 eedebe f6ecda'),
    (58,'vanillashake','b59169 d9ba8a e4cc9e efdab3 f6e7c9'),
]
glass=dict(k='59637b',d='737e95',b='98a9be',g='b3c9d3',i='d2e4e6',w='e9f1ec',r='b56a60',p='da9684',f='f6d9ac',u='efe4c8',v='d9ba8e',z='ad7851',c='633a2c',e='ba5251')


def paint(x,y,c):
    im.putpixel((x,y),tuple(bytes.fromhex(c))+(255,) if isinstance(c,str) else c)


def grid(x0,y0,rows,**colors):
    pal=glass|juice|colors
    for yy,row in enumerate(rows.split('/')):
        for xx,z in enumerate(row):
            if z!='.':paint(x0+xx,y0+yy,pal[z])


def stamp(x,y,dark=None,light=None):
    grid(x-2,y,'.lll./lalal/.aaa.',l=light or juice['s'],a=dark or juice['a'])


def shake():
    grid(11,9,'.ggggggb./ihhhsssab/glmmmmmad/blmmmmmab/blmmmmmab/.glmmmad./.glmmmad./.blmmmad./.blmmmad./.blmmmad./.baaaabd./..iggbd../..gbbbd../.igggbbd./.bdkkkdd.')
    grid(12,7,'..uuv../.uwuuv./uwuvvvu/uvvvzvv')


def smoothie():
    grid(11,7,'..ggggb../.isssssd./ghsssssab/ilmmmmmab/glmmmmmab/blmmmmmab/blmmmmmab/.glmmmad./.glmmmad./.blmmmad./.blmmmad./..blmad../..baaad../...gbd.../...gbd.../.giggbbd./..dkkkd..')
    grid(16,3,'..kkk/..k../.k.../.k.../k..../k....')


def mug():
    grid(17,13,'bggb./...ib/...bd/...bd/...bd/..gbd/bbbd.')
    grid(9,11,'.gggggggb./iihllllsab/glmaaaamal/ilmmmmmmah/blslllllab/blmmmmmmab/blmmmmmmab/blmmmmmmab/blmmmmmmab/blaaaaaaad/.bgggggbd./..bdkkkd..')


def straw(x=10,y=4,flip=False):
    for j,col in enumerate('euueuue'):
        grid(x+(-1 if flip else 1)*(j//2),y+j,col)


def steam(q,x,y,side=1):
    if q<16:
        for j in range(5):
            yy=y-(q*8//15)+j
            if y-5<=yy<=y:
                xx=x+side*(0,0,1,1,0,-1,-1,0)[(j+q//4)%8]
                alpha=(55,110,135,105,46)[j]*min(4,16-q)//4
                paint(xx,yy,(228,218,204,alpha))


def drip(q,x,y,tail,lead):
    if q<14:
        yy=y+q//3
        paint(x,yy,lead if q<12 else tail)
        if 3<=q<11:paint(x,yy-1,tail)


def cherry(x,y):
    grid(x,y,'...o/..o./.tta/tyta/.aa.',o='5e6742',a='8d2841',t='c53d48',y='f38b7e')


def banana(x,y):
    grid(x,y,'....c/...oo/..oho/ohho./voo..',o='e4ab37',h='f5de80',v='bb782d')


def frame(n,colors,t):
    global im,juice
    im=Image.new('RGBA',(32,32))
    juice=dict(zip('amlsh',colors.split()))
    q=(t+n*7)%24
    if n in [5,13,15,17,51,58]:shake()
    if n in [7,22,50,57]:smoothie()
    if n in [12,23,26,40,48]:mug()
    if n==5:
        straw()
        banana(15,4)
        grid(13,10,'hllsh./.sl..s')
        stamp(15,14,'bf873f','f3d87f')
        drip(q,17,10,'eaca72','f9e6ae')
    elif n==7:
        grid(10,4,'..n..../.nnn.../..o.oo./.oyooyo/.ooaao.',o='593665',a='7e486e',y='b491bf',n='708964')
        grid(13,11,'..s../l.m.l/.l.../...a./..s..')
        stamp(15,15,'743f75','bd83b3')
        for age,x,y in [(q,17,9),(q-6,15,10)]:
            if 0<=age<7:grid(x,y-age//3,'h' if age<5 else 's')
    elif n==12:
        grid(9,11,'.gggggggb./ihhhshhhvb/ghswhwhsvb/ilsuwuusab/glsshssllb')
        grid(11,15,'llssmll/mllllmm')
        stamp(13,17,'90572b','db9957')
        steam(q,13,10)
    elif n==13:
        straw(20,4,True)
        grid(12,7,'..sza../.auusl./szmuua./vusmaau/.u.a.l./...a...')
        grid(13,15,'..vs./.ssl./llm../.l...')
        drip(q,15,12,'ad5827','8d4122')
    elif n==15:
        straw()
        cherry(15,3)
        grid(12,9,'uuuaamu/vllmamv/mlllaal/...amm./..aa...')
        grid(13,15,'..ll./llmm./l....')
        drip(q,15,13,'a83049','7e213b')
    elif n==16:
        grid(11,8,'..ggggb../.iissssd./ghllsslab/ihmmmmmad/glmmmmmab/blmmmmmab/blmmmmmab/blmmmmmab/blmmmmmab/.glmmmad./.glmmmad./.blmmmad./.baaaabd./..iggbd../..bdkkd..')
        stamp(15,14,'5d3727','bb7f54')
        if q<12:
            grid(15-q//4,9,'h' if q<9 else 's')
            grid(16+q//5,10,'h' if q<8 else 's')
    elif n==17:
        grid(16,4,'..cz/..zc/.cz./.zc./cz../zc..')
        straw(10,5)
        grid(12,8,'.uwcuv./uvuuvau/vcuzcav/.aa.aa./.m..a..')
        grid(13,15,'.alm./.mal./..al.')
        if q<12:grid(15,8+q//3,'c' if q<9 else 'a')
    elif n==22:
        banana(10,4)
        grid(12,10,'sllllls/.msssm.')
        grid(12,12,'..aaa../.avvva./avcvcva/.avvva./.avcva./..aaa..',v='daad67',c='583122')
        if 8<=q<12:grid(16,14,'z' if q in (8,11) else 'v',v='daad67')
    elif n==23:
        grid(9,9,'...uuvv.../..uwuuuv../.uwuuvuvv./iuuvvvvuvb/gsvsssvsab/ilsmlslmab')
        grid(11,9,'.ee./.ep.')
        grid(11,15,'lmlaaml/mlalalm/lamamml/mlalam.')
        for age,x in ((q,12),(q-5,16)):
            if 0<=age<11:grid(x,19-age//2,'h' if age<9 else 's')
    elif n==24:
        grid(10,10,'.gggggggb./ihhhhhhhvb/glsssssslb/ilslllllab/glmlssmlab/blmmmmmmab/blmmmmmmab/.blmmmmad./.blmmmmad./..blaaad../..iggbbd../...bdkd...')
        grid(11,6,'c......./z..vvv../.cuwuuv./.zuuuvv./.luvvuv./.hsvvs..')
        if q<15:
            grid(13+min(2,q//5),12+q//5,'hs' if q<10 else 'sl')
    elif n==26:
        grid(9,11,'.bbbbbbbd./iglaaaaalb/glaaaaaaab/ilmaaaaamb/blmmmmmmab')
        grid(11,12,'ls...s./s....../..s....')
        stamp(13,16,'43271f','a16742')
        steam(q,15,10,-1)
    elif n==28:
        grid(11,7,'.ggggggb./btttttttd/itttttttb/gtttttttd/gsssssslb/glmmmmmab/blmmmmmab/blmmmmmab/blmmmmmab/blmmmmmab/blmmmmmab/blmmmmmab/blmmmmmab/blaaaaaad/.igggbbd./.bdkkkdd.',t=(140,178,194,61))
        grid(10,3,'c/r/.c/.r/..c/..r/...c/...r')
        grid(12,10,'......./..sssss/llfhhlm/mmgvlma/mmzzamm/llmmmms/.mmmmmm',f='c5c6ad',g='caa780',v='e2d2a7',z='9e6335')
        stamp(15,17,'864922','d19b60')
        if q<12:grid(15+(q//4)%2,12+q//8,'i' if q<7 else 'f',i='ede4cd')

    elif n==32:
        grid(17,14,'azzz./...za/...ca/..zca/ccca.')
        grid(9,13,'.zzzzzzzc./shslllllzc/zsmaaaaamc/zlmmmmmmac/rlmmmmmmac/.zlmmmmac./.zlaaaaac./..bgigbd../...dkkd...')
        grid(10,8,'....u.../...uv.../..uuzv../..vuuuv./.uuuvzvv/uvzvuuuv/vuuvuuvz/.vvvvvv.')
        grid(12,17,'..s../.slsl/..lla')
        steam(q,10,12,-1)
    elif n==37:
        grid(17,10,'bggb./...gb/...bd/...bd/..gbd/bbbd.')
        grid(9,8,'.gggggggb./iihhhhhhsb/ghvvuvvvsb/ilsshhsslb/glssssslmb/bllllllmmb/blmmllmmad/blmmmmmmad/.blmmmaad./.bbaaaabd./..igggbd../....gbd.../....gbd.../..iggibb../..bdkkkd..')
        grid(11,10,'z.v..z./s..v..s')
        if q<16:
            shift=(0,1,2,2,1,0)[q//3]
            grid(12+shift,13+q//8,'sls/.l.')
    elif n==40:
        grid(9,10,'...uuvv.../..uuvvuv../.uwuvuzuv./iuuzvuvsvb/gvssvsllab/ilslmslmab')
        grid(15,6,'...cz/..cz./..cz./.cz../.cz../.z...')
        grid(10,9,'nn.../.on../.oon.',n='7f9150',o='677440')
        grid(11,16,'..o../.lll./slmls/.lll.',o='777446')
        steam(q,13,9)
    elif n==48:
        grid(9,11,'.gggggggb./ihhhhlhhvb/ghsuholsvb/ilslluhsab/glssshhllb',o='a4a368')
        grid(11,16,'...vv/..vov/.vov./.o...',v='e0d895',o='81804e')
        grid(15,8,'..c/..c/.c./.c./c..')
        steam(q,12,10,-1)
    elif n==50:
        banana(10,5)
        grid(12,10,'..llssv/.llsvvl/.svvll./vvlmmm./.lmmm../....sv./..svv../..vl...',v='e9c977')
        grid(12,8,'e.e./.ee.')
        if q<15:
            grid(16-q//4,11+q//5,'vn' if q<12 else 'll',v='f0d483',n='e5ae77')
    elif n==51:
        straw(20,4,True)
        grid(10,5,'.n.n./.ono./eyeea/eyeaa/.aea./..a..',n='74945d',o='587c55',a='aa3346',e='d94753',y='f19677')
        grid(13,10,'uvvsu./.vlssu/.lsll.')
        grid(13,14,'.a.../...s./..m../l.a..')
        for age,x in ((q,14),(q-5,16)):
            if 0<=age<10:grid(x,13+age//3,'s' if age<6 else 'a')
    elif n==57:
        grid(10,4,'..u../.uwu./uwouw/.uvu./..u..',o='bc8436')
        grid(12,10,'vsshhss/.vsssv./..lls..')
        stamp(15,14,'b09779','eddbc0')
        if q<12:grid(13-q//6,6+q//6,'i' if q<9 else 'w')
    elif n==58:
        straw(10,4)
        grid(12,5,'...u.../..uuv../..vuu../.uuuvv./uvvuuuv/uuuvvuv/.vsuvs.')
        grid(16,7,'ee/er')
        stamp(15,14,'b9865e','f2d6ae')
        drip(q,14,11,'e7c696','f5e1ba')
    else:raise KeyError(n)
    return im
