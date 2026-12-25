from PIL import Image
from tools.diner_drinks import base as v

g, p = v.grid, v.paint
T = (170,199,213,101)

# Ramp from transmitted shadow to glint.
design = {
    1: '9e4251 d15d69 e17b80 ed9c97 f6bba9',
    2: 'b6a444 dfd657 eee888 f2eea2 fcf6c8',
    4: '935026 be7432 dc9841 e9b357 f6d79a',
    8: '714638 925e4e ab7965 c89a7f dec1a5',
    10: '932e2b c94b3a d76547 e78061 f1aa84',
    18: 'ad7b28 d39e32 e4ba54 f1d37d f5e3a9',
    20: 'ad802a e1b335 f1ce59 f6df7a fff0ae',
    27: '966129 be8733 d6a94f e4c172 f1d593',
    34: 'b7a24f dbcb6e eadc8a f5eaa6 f9efc3',
    35: '995d27 c48931 dda347 eebe65 f4d58c',
    41: '241c17 241c17 382a22 9d7878 e6e6f0',
    43: '999065 c4b985 d6cf9b e2dcaf f4ebc9',
    44: 'bb6926 e09331 f0ab49 f4c56a f7dd96',
    45: 'a63136 d8544d e57a62 ef9c7d f4bf96',
    46: '7d98ae adc5d1 c8dbe0 e0eaec f3f2ea',
    49: '72282c 9a352c bc4a2d d6673c e69856',
    54: 'b7aba1 ddd3c6 ede5d5 f1eadb faf3e5',
    56: '9c8729 bcb93b d2ce4a e1dd75 f2ec9a',
    60: '5184a7 73aac9 91c3d6 b4d5e0 d5e8e8',
}


def mark(y=16,x=15):
    v.stamp(x,y,v.juice['a'],v.juice['s'])


def trail(age,points,c):
    if 0<=age<len(points)*2:
        p(*points[age//2],c)


def rise(age,x,bottom,top,c=None):
    if 0<=age<=bottom-top:
        p(x,bottom-age,c or v.juice['h' if age in (2,3,7) else 's'])


def foot():
    g(12,17,'..gbd../..gbd../..gbd../..gbd../..gbd../.iggbb./.dkkkd.')


def coupe():
    foot()
    g(10,9,'.ggggggggb./igtttttttbd/bbiiggggbbd/ghslllllsab/.glmmmmmad./.blmmmmmad./..blmmmad../...bllad.../....bad....',t=T)


def tall():
    v.slim()
    g(11,7,'..ggggb../.itttttd./gtttttttb/bgigggbbd/ghslllsab',t=T)


def flute():
    v.fountain()
    g(11,5,'..ggggb../.itttttd./gtttttttb/bgigggbbd/ghslllssb/blmmmmmad',t=T)


def cube(x,y):
    # The upper row starts one full row of drink below the front edge.
    g(x,y,'cch/hcla/.la.',h='dfd9c3',c='b6c4be')


def draw(i,t):
    v.im=Image.new('RGBA',(32,32))
    v.juice=dict(zip('amlsh',design[i].split(),strict=True))
    u=(t+list(design).index(i)*7)%24
    j=u//2
    if i==1:
        tall()
        g(10,6,'.xx./xllx/xhhx/.llx',x='699447',l='9dbf53',h='d5db90')
        g(17,5,'..yy/.yx./.x../x...',y='559158',x='3b7649')
        g(18,6,'.xyy/..xx' if j in (1,2,3) else '.x../.xyy',x='3b7649',y='629958')
        cube(13,12)
        mark()
    elif i==2:
        coupe()
        g(17,5,'..a/..a/.a./.a./.a./a../a..',a='554758')
        g(12,12,'.sllhs./ls..sh./.slss..')
        trail(u,[(13,13),(13,14),(14,14),(15,14),(16,13),(15,13)],'fcf4c1')
        mark(15)
    elif i==4:
        flute()
        g(12,13,'lsllls./.hllls./.cchhe./.ccche./.cche../.ach..',h='f5d276',e='d79a3a',c='e6bc50')
        g(16,4,'yy.../fyy../.ffy./..fyy/...fy',f='f4df85',y='d4ae36')
        cube(13,10)
        trail(u,[(13,11),(13,10),(14,10),(15,10),(15,11)],'f9e3b4')
        v.stamp(15,14,'b87735','f5d276')
    elif i==8:
        v.slim()
        g(12,8,'gsshhhb/wffffsg/ffssssh/lsfhssl/.lsssl.',f='d6b79c',w='eee0cb')
        g(13,13,'.llls/..sl./...l.')
        if j<6:
            p(15+(j in (2,3)),12+j,'cf9a7f')
            if j<4:p(15+(j in (2,3)),13+j,'c09176')
        mark(17)
    elif i==10:
        foot()
        g(11,6,'.ggggggb./igssssssb/.ghllllad/.blmmmad./.blmmmad./glmmmmmad/ilmmmmmad/blmmmmmad/blmmmmmad/.blmmmad./..bllad../...bad...')
        g(16,3,'..z../..z../..z../.y.../.y.../y..../y....',z='438052',y='85a74d')
        g(17,2,'y.z./.zz./..zy' if j in (1,2,3) else 'y..z/.zz./..zy',y='7e9f4d',z='46824b')
        mark(12)
    elif i==18:
        v.fountain()
        v.straw(-1,'666184','b8a7c3')
        g(11,4,'..fff..../.fhhfffe./ghhhfffee/ifffffeeb/gffeheesb/.lelell..',f='eee3c5',h='fff0d6',e='e6cf9b')
        g(16,5,'..x./.xx./prp./rrr./.r..',x='4a7545',r='ae4c53',p='df8a76')
        mark(14)
        rise(u,13,16,10)
        rise(u-4,16,13,9)
    elif i==20:
        flute()
        # A stem with paired leaves, separate from the wheel of cucumber.
        g(10,1,'..x.../yy.xzz/.zyxzz/..yxx./....x./....xy/.....y/.....x',x='347842',y='74b93d',z='569d37')
        g(10,5,'.xxxx./xyhhcx/xhccfx/xhcffx/.yhhx./..xx..',x='488939',y='83bf46',h='d8f595',f='f6f7ce',c='b6dc73')
        g(15,6,'hfffb/ffhfb/hlshb',f='ffefaa',h='fff7d5')
        g(15,11,'cch/hcla/.la.',h='fff0b7',c='ecdd8b')
        g(13,14,'..xx/.xhh/xchx/yyx.',x='99b535',h='eef18e',c='c7d756',y='cfb833')
        rise(u,14,14,9,'fff6d0')
        rise(u-4,17,15,12,'fff4bf')
        rise(u-10,13,16,10,'fff2c2')
        rise(u-17,16,12,8,'fff7d5')
    elif i==27:
        tall()
        g(12,8,'gffhhhb/ifhhffb',f='e4d7b8',h='f5eace')
        cube(14,12)
        mark()
        trail(u,[(12,y) for y in range(11,18)],'dce8df')
    elif i==34:
        g(16,10,'bggb./...ib/...bd/...bd/...bd/...bd/...bd/..gbd/.bbd.')
        g(8,8,'.igggggggb../itttttttttd./.bbigggggbd./..glhsssad../..blmlmmad../.glmmmmmmad./.ilmmmmmmab./blmmmmmmmmad/blmmmmmmmmad/blmmmmmmmmad/.blmmmmmmad./.blaaaaaabd./..igggggbd../...ddkkdd...',t=T)
        cube(12+(j in (2,3)),13+(j in (3,4)))
        g(15,16,'..hh./.shhl/.ssla',h='f7e99d')
        mark(17,13)
    elif i==35:
        v.mug()
        g(10,12,'hssssssh/llhlhhll/llmmmmml/lmmmmmml')
        mark(16,13)
        if j<6:
            g(16,13,'l/'+'l/'*(j//2)+'s',l='dfad48',s='f1c15f')
        if j in (6,7):p(16,11+j,'edb958')
    elif i==41:
        # Primera drinks.dmi / royrogers has six or seven moving beads at
        # 1.2 ds per step. Keep that cadence on the common 24 ds clock.
        g(11,3,'...ggg.../..ibbbd../.gmmmmmdb/gmmmmmmmd/hmmmmmmmh/ihmmmmmhb/imhmmmhmb/immhhhmmb/ilmmmmmmb/ilmmmmmmb/.glmmmmb./.glmmmmb./.glmmmmb./.glmmmmb./.blmmmmb./.blmmmmb./..blmmb../...gbd.../...gbd.../.giggbbd./..dkkkd..',m=(36,28,23,240),l=(56,42,34,240))
        g(17,1,'...w/...r/..w./..r./.w../.r../w.../r...',w='dfdfdf',r='cd0e33')
        g(10,4,'..x./.xy./xprr/.rrr',x='60a558',y='4d8647',p='d43655',r='cd0e33')
        v.stamp(15,13,'372623','533932')
        phase=t*5//6
        # A bead passes behind the bright front lip before reaching the top.
        for x,start in ((13,6),(14,4),(15,0),(16,2)):
            y=18-(phase+start)%10
            if y<=10:
                x,y=17 if x==13 else x, y-2
            p(x,y,'9d7878')
        p(18,12-(phase+2)%4,'9d7878')
        p(*[(15,7),(16,8),(16,7),(15,9),(14,6),(16,8),(14,9),(17,7),(15,8),(16,6)][phase%10],'9d7878')
        if phase in (7,15):p(15,18,'9d7878')
    elif i==43:
        coupe()
        g(11,13,'bbaaaaabd/.glmmmad./.baaaaad./..bllad..',a='87634b')
        g(17,5,'..a/..r/..r/.r./.r./r../r..',a='597141',r='b34839')
        for k in range(3):
            y=j-k
            if 0<=y<5:
                p(14+(y in (2,3)),9-y,(227,214,177,106 if k==1 else 68))
    elif i==44:
        tall()
        g(11,3,'x..../y..../.x.../.x.../..y../..x../...x.',x='508872',y='9ac28a')
        g(16,6,'oo.../ffoo./.ffo./..fo./...o.',o='da7c2d',f='f6c463')
        mark()
        trail(u,[(16,7),(17,7),(17,8),(18,8),(18,9)],'fada8a')
    elif i==45:
        v.slim()
        g(10,8,'kaaaaaaaaak',k='584651',a='795457')
        g(13,5,'..xxx/.q.../rrr../rpr../.rr..',q='5d743f',x='558653',r='9c2c44',p='dc8172')
        mark()
        rise(u,16,15,9)
        if j==4:g(15,9,'s.h/.s.')
    elif i==46:
        coupe()
        g(10,10,'.ifffhhffb./igfhffhhffb/giffffffgbd/.illhhlllb./..glllllb..',f='e9eff0',h='f8f6e8')
        g(16,6,'....a/...a./..b../.a.../a....',a='48525e')
        g(13,17,'ggbgb/.gdb./.ggb./gbgbd')
        if j<7:g(12+j,11,'c./.l',c='c3d9e3')
    elif i==49:
        # A low, squat glass with the original marine cider's ochre belt.
        g(10,9,'...igggb.../..gissssd../..blmmmad../.blmmmmmad./blmmmmmmmad/blmmmmmmmad/gyyyeeyyyyd/byyyyyyyyyd/blmmmmmmmad/blmmmmmmmad/.blaaaaabd./.iggggggbd./..ddkkddd..',e='9a7639',y='ba863e')
        g(13,7,'..l../.slm./.lma.')
        v.stamp(15,14,'87522f','d6a957')
        if j<4:p(15+(j>=2),[6,5,5,6][j],'c7583d')
    elif i==54:
        v.slim()
        g(11,7,'..ffhhb../.iffffeb./gshhhffsb/ifssfflsb/.lmmmsl..',f='ede9dc',h='fcf6e8',e='e0d3bf')
        g(12,13,'l..sl../.lm....')
        mark(17)
        if j<7:g(14+(j in (2,3)),10+j,'sh')
    elif i==56:
        g(10,9,'.ggggggggb./igtttttttbd/bbiiggggbbd/ghslllllsab/blmmmmmmmad/blmmmmmmmad/blmmmmmmmad/blmmmmmmmad/.blmmmmmad./.blmmmmmad./.baaaaaabd./.iggggggbd./..ddkkddd..',t=T)
        g(11,12,'yyo..../yyy..../yoo...x/yo....x/yo...xx/.o...xx/.o..xxx',y='e9b045',o='d79737',x='92ae4b')
        g(9,4,'aa..../..a.../.a.a../..aaaa/.....a/.....a/.....a/.....a',a='ae5d45')
        g(17,10,'.xx./xlhx/xhlx/.xx.',x='689545',l='adcc68',h='e2ec9c')
        mark(16)
        rise(u,17,18,14,'e4eb85')
    elif i==60:
        flute()
        v.straw(-1,'4f8651','93ae64')
        g(16,4,'.xx./xllx/xhlx/.xx.',x='58944a',l='95c969',h='cce789')
        cube(15,10)
        mark(14)
        rise(u,13,14,9)
        rise(u-5,14,13,10)
    else:
        raise ValueError(i)
    return v.im
