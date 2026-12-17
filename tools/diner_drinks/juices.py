from PIL import Image
from tools.diner_drinks import base as v

grid, paint, stamp = v.grid, v.paint, v.stamp

# State and glass colour ramp
drinks = [
    ('starkist','7b391e ae5324 d78038 e8a356 f8d58c'),
    ('lipo','613332 8e4940 b2614e ce8c64 efca8c'),
    ('mushi_kombucha','904717 bf6a26 da9042 e6af68 f4dca3'),
    ('wellcheers','592b71 804192 9e64ae bc8bc7 e4bddf'),
    ('air','356158 50816c 75a881 9fc99d d1e6b9'),
    ('rootbeer','46252a 643629 86513a b47c50 e6b976'),
    ('milk','a7b3c6 d8dfe4 edefeb f2f0e2 fcf8e8'),
    ('soymilk','aba982 d2cd9e e3e0bb e8e4c4 f4efd8'),
    ('coconut_milk','7f4e3b 995f44 bc8258 e2cfb4 f7f4de'),
    ('yoghurt','a09cb8 c9c8d8 e0e0e9 e9e8ef f5f3ed'),
    ('applejuice','b38a39 dcb94a ecd16f f6de87 f9eab0'),
    ('banana','c5a65c e5d485 f3e4a6 f6eaba fdf0c6'),
    ('berryjuice','72253a 9c344c c15567 d57981 ebabba'),
    ('watermelonjuice','9b4353 d0646a e18480 ec9990 f5bab1'),
    ('potato_juice','a57644 ca9b60 dcb27b e7c28c f1dab0'),
    ('pumpkinjuice','ad592a da802b e79d41 f1b958 f5d483'),
    ('carrotjuice','933c20 c25124 d96c2d e99042 f9b465'),
    ('parsnipjuice','ab7439 d69941 e8b35b f2cf88 f5dca1'),
    ('cucumberjuice','6d9948 99be62 b5d27b cde192 e0efb9'),
]


def house(x=15, y=16):
    stamp(x,y,v.juice['a'],v.juice['s'])


def low():
    grid(10,11,'.ggggggggb./iisssssssab/ghlllllllad/blmmmmmmmad/blmmmmmmmad/blmmmmmmmad/blmmmmmmmad/blmmmmmmmad/blmmmmmmmad/blaaaaaaaad/.iggggggbd./..bddkkkd..')


def drop(x,y,t,col):
    if t<10:
        paint(x,y+t//2,col)
        if t in (2,3,6,7):
            paint(x,y+t//2-1,col)


def fizz(t, lanes, tint):
    # spacecola in drinks.dmi advances around 120 ms per source frame.
    # Twenty steps per 24 ds, with individually phased loops for each column.
    for x,bottom,period,offset in lanes:
        paint(x,bottom-(t*5//6+offset)%period,tint)


def render(n,t):
    v.im=Image.new('RGBA',(32,32))
    v.juice=dict(zip('amlsh',drinks[n][1].split()))
    phase=(t+n*7)%24
    step=phase//2
    if n==0:
        v.fountain()
        v.straw(-1,'6f4a45','dfa959')
        fizz(phase,[(13,16,10,5),(14,17,10,0),(16,17,10,7),(17,16,10,2),(15,10,4,0),(18,13,5,1)],'ffedbe')
        grid(13,11,'..s../sssss/.hhh./.hlh./s...s')
        if step<5: paint(13+step,12,'fff2c6')
    elif n==1:
        grid(11,7,'..ggggb../.iissssd./ghsssssab/ihmmmmmab/glmmlllmd/blmmmmmab/.glmmmad./.glmmmad./.blmmmad./.chhhhhy./blmmmmmad/blmmmmmad/blmmmmmad/blaaaaaad/.igggggd./..bdkkd..',c='d0a151',y='955338',h='dfb356')
        fizz(phase,[(13,18,10,1),(14,19,10,6),(16,19,10,3),(17,18,10,8),(12,12,4,1),(18,12,4,3),(15,11,4,2)],'ffcf9f')
        grid(14,11,'.f./fmf/fmf/fmf/.f.',f='e4b85d')
        grid(12,16,'chhhhhy',c='d0a151',y='955338',h='dfb356')
        if step<5:paint(13+step,16,'fff2bb')
        stamp(15,17,'733630','ca8263')
    elif n==2:
        low()
        grid(11,11,'.ihggg../ihlsaih/.llbalb/..maa..',i='e1d7bc')
        grid(15,6,'.ppp./plplp/ppppp/..f../..f../..f../..s..',p='825184',l='d0a1ba',f='f3d9b8')
        house()
        v.dots(phase,0,12,16,(17,))
    elif n==3:
        v.fountain()
        v.straw()
        grid(12,7,'ssh...s/..shhhs/...ll..',h='e2d6d7')
        wings = 'ff...ff/..f.f../...f...'
        if step in (1,4):wings='......./fff.fff/...f...'
        if step in (2,3):wings='......./..f.f../ff.f.ff'
        grid(12,11,wings,f='e0c3d6')
    elif n==4:
        v.base()
        grid(12,11,'gliiiib',l='9dbbbf',i='acccd0')
        stamp(15,16,'477964','a1bf88',True)
        if step<5:
            x,y=15+step//2,7-step
            grid(x,y,'.q./q..',q=(100,150,151,[105,220,210,165,85][step]))
            if step in (2,3):paint(x+2,y,(153,198,200,170))
    elif n==5:
        v.mug()
        grid(9,9,'...sffss./.sffhhffs/ghhfffffsh/iffffsssls/glsfslmlsa/..ml.....',s='d9b37c',h='fff0c9',f='efd59f')
        fizz(phase,[(11,19,5,0),(12,17,5,3),(14,18,5,1),(16,19,5,2),(15,17,5,4)],'e9b880')
        stamp(13,17,'4e2c22','ab673d')
        if step in (1,2,3):
            grid(11,8,'.f./fhf/.sf',f='e7cb99',h='fff1c8')
        elif step==4: grid(11,7,'f.f/.../.s.',f='f2d9ad')
    elif n==6:
        v.slim()
        grid(12,9,'hhhhhhh/hlllllh/lmmllml')
        grid(16,3,'..cc/..i./..c./.c../.i../.c../c...',c='557298')
        stamp(15,16,'7796b1','b0c6d3',True)
        drop(12,10,phase,'fcf8e8')
    elif n==7:
        v.slim()
        grid(12,9,'hsllssh/lmmllml')
        stamp(15,16,'8b9658','bac375')
        grid(13,12,'..x../..x../..x../..x..',x='8b9658')
        leaf='...../xx.../.yxyy/..xx.' if step>4 else '...yy/xx.x./.yx../..x..'
        grid(13,12,leaf,x='87944e',y='a6b963')
    elif n==8:
        grid(10,12,'..igggggb../.ihhhhhhhs./ghhhhhhhhhd/glsffffffld/blmmmmmmmad/blmmlmmmmad/blmmmmmlmad/.bmmmmmmad./.bamaamoab./..bggggbd../...dkkkd...',f='efe7cb',o='824f36')
        grid(16,6,'...a./..c../..a../.a.../.a.../a..../a..../a....',a='625165',c='b98170')
        stamp(15,17,'804a33','c18d5c')
        if step<6:paint(12+step,14,'d7dcd1')
    elif n==9:
        low()
        grid(10,10,'...shhs..../.shhllhhs../ihhhshhhhsb/ghhllllhhhd/blmmmmmmmad')
        grid(11,19,'ccccccccd',c='aa708c')
        stamp(15,15,'a77188','dfa3ac')
        grid(16,6,'...gg/...bd/..bd./..b../.b.../b..../b....' if step>2 else '..gg./..bd./..b../.b.../.b.../b..../b....')
    else:
        if n in (10,12,13,16,17):
            v.slim()
            house()
        elif n==11:
            v.fountain()
            house(15,13)
        else:
            low()
            house()
        if n==10:
            grid(15,4,'..x../..xyy/.rrrr/rhhhr/.rhhb/..rr.',x='754333',y='72954b',r='b3483e',h='f8df9b',b='dba954')
            if step<4:paint(16+step,6,'e88a66')
        elif n==11:
            grid(11,2,'a...../yl..a./yllly./.yyyb./..bb..',a='865834',y='e0af37',l='f8dd79',b='ba812d')
            grid(12,7,'shhhssh/hsshlll')
            if 1<=step<5:grid(16,4,'.h./hlh/.ll')
        elif n==12:
            grid(11,4,'..xx../...x../.phpp./.rrphp/..prr.',x='719350',p='922741',r='bf4660',h='de8a83')
            drop(14,9,phase,'7d213b')
        elif n==13:
            grid(14,4,'...r../..rfr./.rrkrr/hrfrrh/ghhhhg/.gggg.',r='de5558',g='42804e',k='65313b',h='d7e49e',f='f78c77')
            wave=(0,0,1,1,2,2,3,3,2,1,0,0)[step]
            grid(12,10,['hssllls/lrllmmm','lhsslls/.lrlmmm','llrhsss/.llllmm','llsrhss/.mlllsm'][wave],r='743743')
        elif n==14:
            grid(11,7,'.aa../.fla./.flb./.blb./.blb./..ab.',a='966533',f='e4bb70',b='c38a48')
            grid(12,18,'..l...l/llsssll')
            if step<8:paint(14,11+step,'ecd196')
            if 2<step<9:paint(17,10+step,'e5bd88')
        elif n==15:
            grid(10,13,'blmlmmlmlad/blmlmmlmlad/bllmmmmllad/..l.....l../..l.....l../..l.....l../..almmmla..')
            grid(14+(1 if 2<=step<6 else 0),11 if step not in (3,4) else 10,'.ff./ffba',f='ece1a7',b='968043',a='827541')
        elif n==16:
            grid(15,5,'..oo./.wccp/.occ./.oo../.p...',o='ea8836',w='f5ae54',c='de6425',p='b74a24')
            grid(16,2,'..y.x/.xyx./..x..' if step<4 else '.y..x/.yxx./..x..',y='83a644',x='568244')
        elif n==17:
            grid(11,4,'y.x./.yx./fffb/.fwb/.ffb/..fb/..b.',x='6b874e',y='87994f',b='b89d69',f='ebd4a0',w='ffebc1')
            drop(13,10,phase,'f8df9a')
        elif n==18:
            grid(15,9,'.gxxx./gcffcx/xfccfx/xcffcx/.xxxx.',x='487d4a',g='659551',f='f3eebf',c='b6d685')
            grid(11,13,'ssll..sh/..llssl.')
            if step<9:
                y=14+max(0,step-3)
                grid(18,y,'i/a' if step in (2,3,4,5) else 'i',i='e3f2d5',a='84a568')
    return v.im
