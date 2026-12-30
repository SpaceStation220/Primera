from PIL import Image
from tools.diner_drinks import base as V

G,P = V.grid,V.paint

# Five liquid tones per drink. Match the periwinkle glass and low contrast of v2.
recipes = {
'beer': '98702c bf922e d9b33a e7c86a f0e2ab',
'ale': '673332 923e32 ad563d c67c61 dfae8a',
'light': 'a69a67 c4b56d dac884 e1d59d e9e2bc',
'maltliquor': '815526 b87a30 cb963f d6ae57 e7c681',
'whiskey': '78502b a26b33 c28e47 d0a865 dfc391',
'gin': '69888b 85a6a4 9ebfba b1d1cb c7dbcf',
'vodka': '728aa1 90a9c1 a2bad0 b8cfdb d3e1eb',
'tequila': '9a8b5d b9ab76 d9ca83 e4d69f eaddb7',
'rum': '7d6936 a89145 c7ad5e d9c782 e6d699',
'vermouth': '7f6740 9f8052 c3a566 d2bd88 e6d3aa',
'cognac': '7e4c24 ab6b2b c48b3a d7a654 e7c283',
'wine': '712437 9f3841 be4c52 d36a63 e09081',
'kahlua': '574237 786147 988265 b79978 d6c099',
'amaretto': '924419 bc6223 cf8539 dba355 e7c385',
'hcider': '8e4125 b55d2d d08238 dc9f53 e8b774',
'absinthe': '237243 369745 59ad56 84c675 b9d8a4',
'sake': '808c99 94a9b5 acbfcb c5d5dc dce7e5',
'grappa': '815836 ac7549 c79462 d7ae80 e1c596',
'applejack': '712c29 9b4239 b95246 cf7861 dd9777',
'wine_voltaic': 'ae7c26 d3a62d ddc54a e7d56d f2e899',
'ethanol': '7e8782 94a39e a8b8b2 bbcac4 ccdad7',
'fernet': '253c38 3b5648 566e55 708969 94a481',
'champagne': 'a4965c bdb06b d5c988 e6dba2 ece6ba',
'goldschlager': '6793a0 82acb8 a0c2ca b8d0d6 d1e2e4',
'patron': '787958 9a9b7f b7b99b c8c9ae deDEC8',
'kong': '4c3128 704129 91592d b37a3f c39762',
'lizardwine': '602539 853341 a6444b b95953 d37a64',
'trappist': '42252a 632e25 843d29 b36340 d69862',
'aged': '764226 9a5c2c b57c3c c99858 dab279',
'irishcoffee': '4b2c26 66382b 894d33 a86c40 c3986a',
'irish_cream': 'a48267 bf9c78 d3b38a e0c6a5 ebd9b8',
'irishcarbomb': '36242a 4f2e2c 704334 986546 bc9362',
'b52': '562d37 773636 9a5039 c37743 daaa68',
}
assert list(recipes) == 'beer ale light maltliquor whiskey gin vodka tequila rum vermouth cognac wine kahlua amaretto hcider absinthe sake grappa applejack wine_voltaic ethanol fernet champagne goldschlager patron kong lizardwine trappist aged irishcoffee irish_cream irishcarbomb b52'.split()


def bead(t,x,low,high,tone='h'):
    if 0<=t<11:
        P(x,low-round((low-high)*t/10),V.juice[tone if 1<t<9 else 's'])


def wave(t,points,tone='h',speed=2):
    if 0<=t<len(points)*speed:
        P(*points[t//speed],V.juice.get(tone,V.glass.get(tone,tone)))


def foot():
    G(12,18,'..gbd../..gbd../..gbd../.iggbb./igggbbd/.dkkkd.')


def bowl():
    foot()
    G(10,6,'..ggggggb../.igtttttbd./.gtttttttd./gtttttttttb/issssssssab/ilslllllmab/blmmmmmmmab/blmmmmmmmab/blmmmmmmmab/blmmmmmmmab/.ilmmmmmad./.glmmmmmad./..glaaaad../...gbbbd...',t=(181,199,211,95))


def snifter():
    foot()
    G(10,8,'..ggggggb../.ibtttttbd./.gtttttttd./igttttttttb/ghsssssssab/ilslllllmab/blmmmmmmmab/blmmmmmmmab/.glmmmmmad./..glaaaad../...gbbbd...',t=(181,199,211,95))


def coupe():
    foot()
    G(10,10,'.ggggggggb./ibssssslsbd/glhssssslab/blmmmmmmmab/.glmmmmmad./..glmmmad../...glaad.../....gbd....')


def pint():
    G(11,7,'..ggggb../.isssssb./ghsssssab/illllllab/blmmmmmab/blmmmmmab/blmmmmmab/blmmmmmab/blmmmmmab/.glmmmad./.glmmmad./.glmmmad./.blmmmad./.blmmmad./.baaaabd./..iggbd../..bdkkd..')


def tumbler(ice=True):
    G(10,9,'..ggggggb../.igttttttd./itttttttttb/gtttttttttb/ihssssssaab/illlllllmab/blmmmmmmmab/blmmmmmmmab/blmmmmmmmab/blmmmmmmmab/blaaaaaaabd/.iggggggbd./..ddkkddd..',t=(170,199,213,101))
    if ice:
        G(11,11,'.eeg...../egch..geb/.cbl.eech/.sl..glb./..m.sll../....abm..',e='bccfd4',c='a7babf')


def foam():
    G(11,7,'..fffee../.fffheee./gfffeeeeb/ieeeceecb/.lcslsl..',f='eee3c5',e='dfcda5',c='d6b985')


def mug():
    G(17,12,'bggb./...ib/...bd/...bd/...bd/...bd/..gbd/bbbd.')
    G(9,10,'.gggggggb./iissssssab/glmmmmmmaa/ilmmmmmmab/blmmmmmmab/blmmmmmmab/blmmmmmmab/blmmmmmmab/blmmmmmmab/blmmmmmmab/blaaaaaaad/.bgggggbd./..bdkkkd..')


def steam(t,x,y):
    if 0<=t<14:
        for i in [0,1,2]:
            j=t//2-i
            if 0<=j<5:
                P(x+[0,0,1,1,0][j],y-j,(218,211,200,92 if i==1 else 57))


def slimshot():
    G(11,9,'.ggggggb./igttttttb/gtsssssab/ihlllllab/blmmmmmab/blmmmmmab/blmmmmmab/.glmmmad./.glmmmad./.blmmmad./.baaaaad./.igggbbd./..dkkkd..',t=(173,198,214,106))


def bar(n,t):
    # All motion is staged against the final artwork. Each glass has a long hold.
    u=(t+7*list(recipes).index(n))%24
    if n in ('beer','ale','light','maltliquor'):
        pint()
        if n=='beer':
            foam()
            # Staggered columns meet the head at different times. Leave the
            # embossed snout in place and let the beads show through faintly.
            for x,shift in [(13,0),(15,5),(17,2)]:
                age=(t+shift)%8
                y=20-age*9//7
                P(x,y,'ffefab' if age in (2,3,5,6) else 'f2d378')
                if age in (1,5):P(x,y-1,'f8df94')
                if age==7:P(x,10,'fff4cd')
            P(14+(t//4)%3,9,'faedcc')
        elif n=='ale':
            G(11,8,'.fffeee../ifssssseb/.efsssle./..feeel..',e='d1a588',f='e4c3a9')
            if u<9:
                G(14,8,['.l.','lsl','.hl','..h','.s.'][u//2])
        elif n=='light':
            G(12,8,'ghghhhg/hhhsssh/.llhll.',h='eee4c6')
            bead(u,17,20,10)
        else:
            G(11,7,'..eeeeh../.effffee./geeeeeecb/.lccscl..',e='ddc391',c='c89857')
            G(13,16,'.sl../..ls./..s..')
            for j in range(3):bead(u-2*j,14+j,16-j,10)
    elif n in ('whiskey','gin','vodka','tequila','rum','vermouth','amaretto','hcider','absinthe','kong','aged'):
        tumbler(n not in ('aged','kong','whiskey','vodka'))
        if n=='whiskey':
            # The broad cube has a cold top, a steep dark bevel and two
            # amber faces. Keep a full row of liquor between glass and ice.
            G(10,9,'..ggggggb../.itttttttd./giiigggggbd/glssssllmab/ilmmmmmmmad/blmmmmmmmad/blmmmmmmmad/blmmmmmmmad/blmmmmmmmad/blmmmmmmmad/blaaaaaaabd',t=(170,199,213,101),l='da8b31',s='e1a956',m='ae5721',a='753522')
            G(12,13,'..eeh./.ewwhb/whhhbb/ittcba/.tccla/..lla.',e='c3d8d6',w='fff0c3',h='e9c88d',b='a26336',c='dc8e3e',i='ffd798',t='e6ad58',l='c87826',a='783421')
            path=[(12,15),(13,14),(14,14),(15,13),(16,13),(17,14),(17,15)]
            wave(u,path,'fff4d4')
            if 2<=u<16:P(12+(u-2)//2,18,'e89841')
        elif n=='gin':
            G(15,8,'...a./..laa/.ll../..qqq/.qzzq/..q.q',a='558569',l='849c67',q='59617e',z='485974')
            wave(u,[(17,10),(16,11),(15,12),(15,13),(14,14)],'b3d598')
        elif n=='vodka':
            # Clear, chilled glass with a transparent centre. Chill reads from
            # condensation against the side of the tumbler, not a central cube.
            G(10,9,'..ggggggb../.itttttttd./giiigggggbd/btttttttttd/iglssssssbd/igxxxxxxgbd/igxxxxxxgbd/bgxxxxxxgbd/bgxxxxxxgbd/bggixxxggbd/bgiiiggggbd',t=(183,214,220,86),x=(171,201,211,162),s='e0ebee',l='edf6f1')
            V.stamp(15,17,'8fa9b7','c1d5db')
            P(18,16,'e0edeb')
            if u<9:P(12,14+u//4,'f7fffd')
            if u<19:
                y=16+max(0,(u-8)//3)
                P(12,y,'f8fffb')
                P(13,y,'91aebb')
                if u>=8:P(12,y-1,'d7f0f3')
        elif n=='tequila':
            G(10,9,'.lhihh...../ihhhghg....',h='e7e1ce')
            G(16,8,'.llla/lhhma/.hma./.ma..',l='bcce72',h='e7e6a1',m='8fb254',a='718f46')
            wave(u,[(11,10),(12,9),(13,9),(14,9),(15,10)],'efe9d9')
        elif n=='rum':
            G(12,17,'llmm.../.lassll')
            wave(u,[(13,17),(14,17),(15,18),(16,18),(17,18)])
        elif n=='vermouth':
            G(15,8,'.rss./.r..s/.sr.s/..ss./..r..',r='bd7342',s='e6ad58')
            wave(u,[(16,9),(17,8),(18,9),(18,10),(17,11)],'f3d982')
        elif n=='amaretto':
            G(11,11,'..s...../..hsl.ss/.slas.hl/.ma..al.',h='f0c684')
            wave(u,[(13,12),(14,12),(15,13),(16,13),(17,12),(18,12)],'e8c897')
        elif n=='hcider':
            G(11,8,'.rrr./rhfrr/.rfrr/..rr.',r='aa4637',f='ebc683')
            bead(u,14,15,12)
        elif n=='absinthe':
            G(12,14,'sss..../.ls.ll./..ll...')
            if u<12:
                G(12,14,['..h..','..hh.','.hhh.','..hhh','...sh','....s'][u//2],h='acd788')
        elif n=='kong':
            G(11,12,'.bla..lb./.gg..ill./aasssssaa/.laa.aa../.la...al./..laaal..',i='c9af8b',g='aa876c',b='b8b2a1')
            if u<10:
                z=12+u//2
                P(z,17,V.juice['l']);P(z+1,18,V.juice['l']);P(z+2,18,V.juice['l'])
        else:
            G(11,11,'...ggcch./...hllhc./lllaaacll/lmmmmmmma/..l...la./..l...la./lm...alm./lllsllma.',c='cdb894',g='b2bdbe')
            wave(u,[(12,18),(13,18),(14,18),(15,18),(16,18),(17,17)],'d5a467')
    elif n=='cognac':
        snifter()
        G(12,16,'lmmmlsl/.alsla.')
        wave(u,[(13,16),(14,17),(15,17),(16,17),(17,16),(16,17)],'d8aa5b')
    elif n=='wine':
        bowl()
        G(16,6,'...aa/..a../.a.../ar...',a='773642',r='a74148')
        wave(u,[(12,10),(13,10),(14,11),(15,11),(16,11),(17,10)],'dd8176')
    elif n=='kahlua':
        coupe()
        V.fruit(17,7)
        G(12,11,'..aa../.aala./.llla.',a='5d392e')
        wave(u,[(13,12),(13,13),(14,13),(15,13),(16,12),(15,12)],'e0c58f')
    elif n=='sake':
        # One glazed ochoko, with a cobalt version of the house mark.
        G(10,12,'.bgggggggb./giihhhhhhib/ighsssssghb/bigggggggbd/bigggggggbd/.igggggggb./.iggggggbd./.bigggggbd./..bigggbd../...bbbbd.../...dkkkd...')
        G(11,14,'bgggggggb/.ibbbbbd.')
        V.stamp(15,17,'576e94','889fbb',True)
        steam(u,15,11)
    elif n=='grappa':
        foot()
        G(12,6,'.ggggb./.ihhgb./..gbd../..gbd../..glb../.islmb./ghllmab/glmmmab/.glaad./..gbd../..gbd../..gbd..')
        wave(u,[(15,7),(15,8),(15,9),(15,10),(15,11),(15,12)],'f0dbaf')
    elif n=='applejack':
        G(9,8,'...ggggggb.../..gssssssab../.ghssssssaab./.gllllslmmab./igllllmmmmmad/ilmmmmmmmmmad/glmmmmmmmmmad/blmmmmmmmmmad/blmmmmmmmmmad/blmmmmmmmmmad/.glmmmmmmmad./.glmmmmmmmad./..glaaaaabd../..bgdddbbd.../..dk...kkd...')
        G(15,5,'.....aa/..allaa/.aala../.r...../r......',a='5a8846',l='88ae59',r='744b3f')
        wave(u,[(16,7),(17,7),(18,6),(19,6),(20,5)],'b3c979')
    elif n=='wine_voltaic':
        bowl()
        G(11,10,'hqqqqqqqh/lshqqqhsa/lssyllyma/llysssyma/llysllyma/llmyslyma/.llmslla./.llmmlla.',q='fff785',y='f7da2d',m='deac12',s='f1d61f',l='f8c322',h='fff7b2')
        # A crown of alternating electrical points closes briefly into an arc.
        arc=[(10,9),(10,8),(11,7),(12,6),(13,5),(14,5),(15,4),(16,5),(17,5),(18,6),(19,7),(20,8),(20,9)]
        for j,(x,y) in enumerate(arc):
            k=(j-2*t)%12
            if (t+j)%2==0 or k in (0,1):
                P(x,y,'ffffac' if k<2 else 'ffed18')
        for x in (12,15,18):
            y=11+(t+x)%4
            P(x,y,'fff9ae' if y<13 else 'ffe74c')
    elif n=='ethanol':
        V.slim()
        G(12,8,'itttttb/gtttttb/gtttttb/gssssab/.lllmma',t=(166,194,204,82))
        G(12,15,'g.....d/.gl...d/.gl...d/.gl...d')
        if u<10:
            x=[0,1,1,2,2][u//2]
            P(15-x,12,V.juice['h']);P(15+x,12,V.juice['h'])
    elif n=='fernet':
        slimshot()
        G(11,10,'.la..l./..ml.a./....a..',l='78915e')
        wave(u,[(14,17),(15,18),(16,18),(17,17),(17,16)],'7d9365')
    elif n=='champagne':
        foot()
        G(12,4,'.ggggb./gtttttb/issssab/glhlmab/blmmmab/blmmmab/blmmmab/blmmmab/blmmmab/blmmmab/.glmab./.glmad./.blaad./..gbd..',t=(172,204,217,87))
        for j in range(3):bead(u-2*j,15+(j%2),15,7)
    elif n=='goldschlager':
        coupe()
        G(11,5,'k.../k.../.d../.d../..b./..b./...d')
        G(12,12,'.f...f./...q.../..f..q./....f..',f='ccb157',q='b9a057')
        if u<10:
            P(13+u//5,12+u//4,'e4c461')
            P(17-u//5,13+u//4,'ecd381')
    elif n=='patron':
        coupe()
        G(17,5,'...k/...d/..d./..b./.d../.b../d...')
        G(13,15,'llhsl/.sll.',s='c8a556')
        wave(u,[(20,6),(19,7),(19,8),(18,9),(18,10),(17,11)],'b0c1cb')
    elif n=='lizardwine':
        bowl()
        G(12,13,'ala.ala/.a.l.a./..ala../...a...')
        wave(u,[(13,13),(17,13),(15,14),(15,15)],'cb7167',3)
    elif n=='trappist':
        snifter()
        G(10,9,'..eeeeefb../.eefffffeb./geeeeeeeeeb/ieccccecccb/.lc...lc...',e='cd9f67',f='e6be83',c='ae6e40')
        if u<12:
            G(12,13,['c','e/c','e/c/c','c/c/e','./c/c','././c'][u//2],c='b17b51',e='d7aa74')
    elif n=='irishcoffee':
        mug()
        G(9,8,'...ffiif../..fiiiiif./.fifffifff/ifffhhffhg/.llhhsssl.',f='e5d7b6',i='ece5cc',h='cab48d')
        G(12,16,'..s../.slsl/.aa..')
        steam(u,14,7)
    elif n=='irish_cream':
        tumbler(False)
        G(11,11,'.hf...fh./hfss.fsh./hlslflamm/.llssma..',f='e6cfaf')
        wave(u,[(13,14),(14,15),(15,15),(16,14),(15,13),(14,13)],'efddc4')
    elif n=='irishcarbomb':
        pint()
        foam()
        G(11,9,'iffhfhhhb/ifeeefeeb/.effeeef./.ecmeccc./....c....',f='e8d9b6',e='d4be95',c='b9986b',h='ecdebd')
        if u<10:G(14,10,['.c.','.l.','clc','cc.','..c'][u//2],c='b99969')
    elif n=='b52':
        slimshot()
        G(12,10,'.ttttt./.ossooa/ioooooa/.ccccc./.fffff./.fffff./.bbbbb./.bbbbb./.baaaa.',t='ebb777',o='cc823f',f='d6bd91',c='af8158',b='673938')
        wave(u,[(14,11),(14,12),(14,13),(14,14),(14,15),(14,16),(14,17)],'e5b97b')
    else: raise ValueError(n)


def draw(n,t):
    V.im=Image.new('RGBA',(32,32))
    V.juice=dict(zip('amlsh',recipes[n].split(),strict=True))
    bar(n,t)
    if n=='beer':
        V.stamp(15,15,'a66432','e3b857',True)
        for x,age in [(13,t%8),(15,(t+5)%8),(17,(t+2)%8)]:
            if 3<=age<=4:P(x,20-age*9//7,'f9d880')
    elif n=='light':V.stamp(15,16,'aa904f','e6d798')
    elif n=='hcider':V.stamp(15,16,'9a4331','cf8449',True)
    elif n=='fernet':V.stamp(15,13,'314a40','67846a')
    elif n=='ethanol':V.stamp(15,16,'9c685f','d3a68f',True)
    elif n=='cognac':V.stamp(15,13,'844323','ca8c42')
    elif n=='irishcoffee':V.stamp(13,16,'4d2b24','a96b47')
    return V.im
