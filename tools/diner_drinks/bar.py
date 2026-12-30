from PIL import Image
from tools.diner_drinks import bottles as B
V = B.V

G,P=V.grid,V.paint
menu={
3: '2e657c 4b8aa3 7eb8c9 94cdda bce0e3',
9: '442125 68292e 903631 a54b3e c87c57',
11: '502b31 783d35 965744 ad6c53 cd967e',
14: '285644 42784b 66994d 9baa55 c9bf71',
19: '27643e 559939 83ba47 abd66b c7e391',
21: '51316c 7643a0 9755ba b078ce c99ada',
25: '774077 97508f b76ba8 d397c8 e2afdb',
36: '762628 9f3231 bd5241 d67557 e9a578',
38: '738699 8da2af aabcc8 bbcdd2 d5e4e6',
39: '824a35 a46246 bf8056 dca073 ecc498',
47: '562c29 783e35 a15846 c47f70 e4aca2',
52: '545128 827e38 a09d4e c7c171 e3d99d',
55: '945124 c3792a dd9a3e e7b665 f1cf89',
62: '8c702d be9833 d6ae49 e4c673 ede1a9',
63: '895226 b37631 d09449 e5b663 eccd8e',
64: '764736 a7684f c68d61 d9b684 e5d2a7',
}


def rocks():
    B.tumbler(False)
    G(10,10,'.itttttttd./igtttttttbd/bbiiggggbbd/ghsllllsmab',t=(170,199,213,101))


def twin_straw():
    G(16,6,'.a..a/.a..a/.a.a./.a.a./.aa../.aa..',a='4b3949')


def flame(u):
    B.snifter()
    # Two independent rhythms. Blue tongues curl, split and shed a single spark.
    # Light inside the glass follows the taller tongue one frame later.
    tongues = (
        '.....q.../....qa.../....ab..q/.q.aab..q/.a.abb.a./.abbaaba./.abbhbbba/..bhiihb.',
        '....q..../...qa..../...ab...q/q..abb.aq/a..bbb.a./.aabbbba./.abhibbb./.bhiiihb.',
        '...q...../..qa...../..qbq..q./..aabq.../.aabb..a./.bbbab.aq/.bhbbaba./.bhihhbb.',
        '........./...q...../..a....q./.aa...qa./.ab..qba./.aba.abba/.abhbbhba/.bhhhihb.',
        '........./.......q./.q....aa./.q....bq./.a...aba./..baaabb./.abbabhba/.bhhhiih.',
        '......q../......a../.q...ba../....qba../.a..abb.q/qa.aabb.a/.abbhbba./.bbhiihb.',
        '.....q.../.....aa../.....ba../..q.ab.../....abb.a/.a.aaabba/.abbbhba./.bbhihhb.',
        '........./.....q.../..q...a../..a..qa.q/.ab..aa.a/.abaabbba/.abbbhbb./.bhihhhb.',
        '........./...q...../..aa...q./..ba...a./.aba..a../.aaba.bb./.abhbabba/.bhiihhb.',
        '........./..q....../..a.....q/q.aa..aa./a..b..ba./.abbaaab./.abhbbba./.bhiiihb.',
        '........./.......q./.q...qa../..a..aa../..a.aba.q/.abaaba.a/.abbhbba./.bbhhhbb.',
        '........./.....q.../...q.a.../.q..ab..q/.a..aba.a/.ba.abbba/.abbbhbb./..bhiihb.',
    )
    core = (
        '.bhwiihb./.ahwwiha./..ahiha..',
        '.bhwihhb./.biiwiha./..bhihb..',
        '.bhiihhb./.biiwwhb./..ahihb..',
        '.bbhiihb./.ahiwwib./..bhiha..',
        '.bhiiwhb./.ahiwwhb./..ahiha..',
        '.bhiwhhb./.ahwwiha./..bhihb..',
    )
    pose=u%12
    top=tongues[pose].split('/')
    pool=core[u%6].split('/')
    if u>=12:
        top=[row[::-1] for row in top]
        pool=[row[::-1] for row in pool]
    colours=dict(q=(79,63,224,202),a='594ced',b='736bfb',h='9894ff',i='babaff',w='e0e5ff')
    G(11,1,'/'.join(top+pool),**colours)
    # Violet caustic at the liquid line, amber body and fixed foot below.
    G(11,12,'.vhhihhv./..vvovv../...crr...',v='926fb4',h='af9dde',i='d0c0f1',o='a781aa',c='985f6a',r='97596b')
    x=15+(-1,-1,0,1,1,0)[u%6]
    P(x,13,'c9abdc')
    P(x,14,'ad7b96')


def sting(t):
    # Four disguises on the same nine-pixel fountain glass. A diagonal sweep
    # changes the whole face in one beat, like the eight poses of the original.
    masks=(
        ('16633c 259449 6ab847 dddd32 f5eb87 c32342',
         'cclllla/cclyyla/clyhyla/clyyrra/cyyyrra/clyyyla/clyylla/cylllla/cllllma'),
        ('840f32 c81b37 e64242 f4cbc3 fde8d1 ff8242',
         'cccllla/cllllla/cllyyya/clyyhya/cylllla/clyyyla/clllyha/cyyyllr/lllmrrr'),
        ('45196e 722296 9944c4 cda9f4 ecd8ff f1a347',
         'cccllla/cllllla/cylllya/clyyyla/cyhyhya/cyyyyya/cylylya/cllllla/clrlrla'),
        ('99301c e5531c f5831e ffc94f fff0d3 b92330',
         'cccllla/cllllla/chlhhha/chlllha/chllhha/chlllha/chlhhha/cllllra/clllrra'),
    )
    # The silhouette never changes. A silver pull tab sits behind the near lip.
    G(11,7,'..ggggb../.igtgtbd./igtdktggb/gigggggbd/glmmmmmad/blmmmmmad/blmmmmmad/blmmmmmad/blmmmmmad/blmmmmmad/blmmmmmad/blmmmmmad/blmmmmmad/blmmmmmad/blaaaaabd/.igggbbd./..bdkkd..',t='78869d')
    palettes=[dict(zip('amcyhr',col.split(),strict=True)) for col,_ in masks]
    faces=[rows.replace('l','m').split('/') for _,rows in masks]
    G(12,21,'bggggbd')
    phase=t%8
    for j in range(10):
        for i in range(7):
            # One wipe wraps right, one left, one travels upward through the drink.
            offset=(i*2+j//2,12-i*2+j//2,2*j-i//2)[t//8]
            key=(phase//2+int(phase%2 and offset<8))%4
            kind=faces[key][j][i] if j<9 else 'mmmaaaa'[i]
            if j==0 and 1<=i<=5:kind='c'
            if offset==8 and phase%2 and kind=='m':kind='c'
            P(12+i,11+j,palettes[key][kind])
    # Small slivers of light give the animated label a fixed glass surround.
    G(11,11,'i.......b/g.......b/g.......b')


def hive(u):
    # Narrow spiral, dark cocktail picks and the three original violet sparks.
    G(10,7,'..ggggggb../.isssssssb./ghsshhsslab/illshllhhbb/bmlhlmmllab/bllmmmllmab/.lllsslmad./..gllmmad../..blmllad../...llsla.../...lmlma.../...llmla.../...gllad.../....gbd..../...lgmbd.../..blllmad../...dkkkd...',g='be9cbe',b='aa80a7',d='83517d',k='643d69')
    G(9,6,'aa.........a./..aa......a../...a......a../...a.........',a='583451')
    G(12,10,'..llss./.llmm../llm..l./..lll../.lla.../.mla.../..llsl./.ll....',l='ca87ba')
    for j,(x,y) in enumerate([(10,4),(16,3),(20,5)]):
        age=u-j*4
        if age in (0,1,4,5):P(x,y,'ae74aa')
        if age in (2,3):G(x-1,y-1,'.l./lhl/.l.',l='a66aa3',h='c587bc')


def draw(i,t):
    V.im=Image.new('RGBA',(32,32))
    V.juice=dict(zip('amlsh',menu[i].split(),strict=True))
    u=(t+5*list(menu).index(i))%24
    if i==3:
        V.slim()
        G(10,7,'.ggggggggb./gbsssssssgb/glhlmllmlab/blllhllmlab/.gggiigggb./..blllmab..')
        G(17,5,'...q/..q./..q./.q../q...',q='344568')
        G(12,21,'bllllab/.udddd./.uuaau.',u='42487b',a='555b91')
        V.stamp(15,16,'39758d','78b4c3')
        if u<10:G(13,12,['.s./.../...', '.h./.s./...', 'shs/.s./.l.', '.hs/.l./...', '..s/.../...'][u//2])
    elif i==9:
        rocks();twin_straw()
        G(12,14,'.aallm./.alssl./..llaa./...ma..')
        V.stamp(15,17,'58202b','913c3d')
        B.wave(u,[(13,15),(14,15),(15,15),(16,14),(17,14)],'cf725e')
    elif i==11: flame(t)
    elif i==14: sting(t)
    elif i==19:
        G(10,9,'..ddkkkdd../.btttttttd./btttttttttd/btttttttttd/bssssssssad/bilmmmmmald/bblmmmlmlad/bglmmmmmmad/.blmmmmmab./.blmmmmmab./..bllaaab../...ddkkd.../...dkkkd...',t=(70,93,125,94),b='54749b',d='395273',k='304360')
        G(10,6,'q...q/l...q/.q..q/.q..q/..l.q/..q.q/..q.q/...lq/...qq/....q',q='243a47')
        B.bead(u,16,18,14)
    elif i==21:
        B.mug()
        G(11,13,'ohhhho/.llhl./..hl../..al../.lhll./ohhhho',o='b1abcb')
        B.wave(u,[(13,14),(13,15),(13,16),(13,17)],'dfcbe3',3)
    elif i==25: hive((t+2)%24)
    elif i==36:
        V.fountain()
        G(15,3,'....bb/...bb./..bb../.bb.../b.....',b='588bbb')
        G(12,8,'cc..cc./.cccm../...cc../..smcc./..cs.../.cc..a./.c..a..',c='dba58c')
        B.wave(u,[(13,9),(14,9),(15,10),(16,10),(17,11),(16,12)],'e5c4a8')
    elif i==38:
        V.slim()
        G(12,8,'gtttttb/itttttb/glsssab/glhlsab',t=(158,178,197,90))
        V.stamp(15,16,'758d9f','b1c7d0',True)
        B.wave(u,[(12,11),(12,12),(12,13),(13,14),(13,15)],'d3e2e8')
    elif i==39:
        G(17,12,'asssa/...al/...al/...al/...al/..laa/llla.')
        G(9,9,'..sssssaa./.cceehccha/cclccceeca/lsllllllaa/lmmlmmmlaa/lmmmmmmmaa/lmmmlmmaaa/lmmmlmmaaa/lmmmmmmmaa/.lmmlmmaa./.lmmmmmaa./..lmmmaa../...aaaa.../...kkka...',e='c1d9be',c='94b796',k='805140')
        G(16,8,'.lla./lhhla/.lhha/..la.',h='b3d275',l='84a546',a='5d8938')
        V.stamp(14,16,'8b543a','c68759')
        B.wave(u,[(11,14),(11,15),(11,16),(11,17),(12,18)],'e2aa73')
    elif i==47:
        G(10,11,'.ddddddddd./bgggggggggb/bihhhhhhhhb/bsssssssssb/blmmmmmmmab/blmmmmmmmab/bllmmllmaab/.bllmmmmad./..blaaaad../..iggggbd../...dkkkd...',d='527fa2',b='719bb8',g='a4cfda')
        G(12,13,'a...a.a/..a....',a='67464a')
        B.wave(u,[(13,16),(14,15),(15,14),(16,14),(17,13)],'dfafa1')
    elif i==52:
        # One split bowl on a shared foot. The central red seal binds the two halves.
        B.foot()
        G(10,7,'.gggb.bggb./ghhhgbghhhb/ghhhgbghhhb/glslgbglslb/blmmgbglmad/blmmgbglmad/blmmgbglmad/blmmgbglmad/.lmmbgbmad./.glmmblmad./..glaaaad../...gbbbd...',h='dad6a3')
        V.stamp(15,12,'873831','c36948',True)
        B.bead(u,12,15,10);B.bead(u-4,18,15,10)
    elif i==55:
        G(18,13,'bbb./..gb/..bd/..bd/..bd/.bbd/bdd.')
        G(9,7,'..gggggb../.issssssb./bghhhsslab/blmmmmmmab/blmmmmmmab/blmmmmmmab/blmmmmmmab/bgddddddbd/bgbbbbbbbd/bgbbbbbbbd/bgbbbbbbbd/bgbbbbbbbd/bgddddddbd/bgbbbbbbbd/.gggggggd./.ddkkkkkd.')
        G(10,6,'.rh....q.q/rh.....q.q/.......q..',q='627442')
        V.stamp(14,16,'905036','cd965a')
        B.wave(u,[(10,15),(10,16),(10,17),(10,18),(11,19)],'d4e2dc')
    elif i in (62,63):
        rocks()
        G(13,14,'ceys/ehca/laa.',e='d2c7a6',y='e0cea1',c='b6c4be')
        if i==62:
            V.fruit(16,6)
            B.bead(u,17,18,14);B.bead(u-4,12,17,14)
        else:
            V.fruit(9,6)
            G(11,13,'fhhffhffh/.h....f..',f='e7d6a5')
            if u<10:G(16,13,['.s.','.l.','lsh','..s','..h'][u//2])
    elif i==64:
        rocks()
        # A pale foam cap over two ribbons of cream and a dark Kahlua base.
        G(10,9,'..ggggggb../.ifhhhhhhd./giwwgggggbd/ifhwwffhhfb/ifhffhhfhlb/blffllllfab/bmlllmllmab/blmmlmmmaab/blammaammab/bmaaaaaaaab',w='fff0cf',h='f5daad',l='cd9261',f='f0bc86',m='96482e',a='512434')
        twin_straw()
        phase=(t//2)%12
        curl=[(13,14),(14,14),(15,14),(16,15),(16,16),(15,16),(14,16),(14,15),(15,15),(15,14),(14,14),(13,13)]
        for j in range(3):
            x,y=curl[(phase-j)%12]
            P(x,y,['fff0d4','f7cd96','e1a363'][j])
        P(18,14+(phase//2)%3,'e4aa74')
    else: raise ValueError(i)
    return V.im
