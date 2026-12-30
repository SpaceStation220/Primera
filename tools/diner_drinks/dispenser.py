from PIL import Image

glass=dict(k='59637b',d='737e95',b='98a9be',g='b3c9d3',i='d2e4e6',w='e9f1ec',r='b56a60',p='da9684',f='f6d9ac')


def paint(x,y,c):
    im.putpixel((x,y),tuple(bytes.fromhex(c))+(255,) if isinstance(c,str) else c)


def grid(x0,y0,rows,**colors):
    pal=glass|juice|colors
    for yy,row in enumerate(rows.split('/')):
        for xx,z in enumerate(row):
            if z!='.':paint(x0+xx,y0+yy,pal[z])


def stamp(x,y,dark,light):
    grid(x-2,y,'.lll./lalal/.aaa.',l=light,a=dark)


def slim():
    grid(11,7,'..ggggb../.iissssd./ghsssssab/ihmmmmmab/ghmmmmmad/blmmmmmab/blmmmmmab/blmmmmmab/blmmmmmab/.ilmmmad./.glmmmad./.glmmmad./.glmmmad./.blmmmad./.baaaabd./..iggbd../..bdkkd..')


def low():
    grid(10,10,'.gggggggb./iissssssab/glmmmmmmab/blmmmmmmab/blmmmmmmab/blmmmmmmab/blmmmmmmab/blmmmmmmab/blmmmmmmab/blmmmmmmab/blaaaaaaad/.bggggggd./..bdkkdd..')


def coffee(t):
    # Porcelain lip and a shallow band of crema on black coffee.
    grid(17,13,'bggb./...ib/...bd/...bd/...bd/...bd/..gbd/bbbd.')
    grid(9,11,'.gggggggb./iihllllsab/glmaaaamal/ilmmmmmmah/blslllllab/blmmmmmmab/blmmmmmmab/blmmmmmmab/blmmmmmmab/blaaaaaaad/.bgggggbd./..bdkkkd..')
    stamp(13,16,'7d4b35','c09467')
    # A wisp unrolls, then dissipates. The cup never moves.
    q=(t+5)%24
    if q<16:
        for j in range(5):
            y=10-(q*8//15)+j
            if 5<=y<=10:
                x=13+(0,0,1,1,0,-1,-1,0)[(j+q//4)%8]
                alpha=(55,110,135,105,46)[j]*min(4,16-q)//4
                paint(x,y,(228,218,204,alpha))


def cream(t):
    # Small pitcher with a folded spout and a cool glass handle.
    grid(17,13,'bggb./...gb/...bd/...bd/...bd/..gbd/bbbd.')
    grid(9,10,'igggggggbd/.ihhhhhsab/..ihsssabd/..ilmmmad./..glmmmad./.glmmmmmab/.glmmmmmab/.blmmmmmab/.blmmmmmab/.blmmmmmab/.blaaaaabd/..iggggbd./...bdkkd..')
    stamp(14,16,'b28864','e3b58a')
    q=(t+16)%24
    if q<13:
        y=11+q//3;x=10+(1 if q>=3 else 0)
        paint(x,y,juice['h'] if q<10 else juice['l'])
        if 3<=q<10:paint(x,y-1,juice['s'])


def grenadine(t):
    # Pomegranate calyx on the far rim of a small syrup measure.
    grid(11,9,'.ggggggb./iissssslb/ghmlmlmad/glmmmmmab/blmmmmmab/blmmmmmab/.glmmmad./.glmmmad./.blmmmad./..blmad../..baaad../...gbd.../.giggbbd./..dkkkd..')
    grid(15,5,'a.a.a/.lal./.mma./shama/.ama.',a='8d253e',m='bf3641',l='df6042',h='e7906b')
    q=(t+9)%24
    if q<15:
        y=11+q//3
        paint(16,y,juice['a'])
        if 3<=q<=10:paint(16,y-1,'a3243c')


def limejuice(t):
    slim()
    grid(15,5,'.aaa./almma/amhla/alhla/.aal.',a='498841',l='a6d164',m='d2e891',h='f0eeb5')
    stamp(15,16,'69a35e','b8dbaa')
    q=(t+2)%24
    if q<9:
        x=12+q//2;paint(x,10,juice['h']);paint(x+1,10,juice['s'])


def menthol(t):
    # A cool, angular cup with two folded mint leaves.
    low()
    grid(11,6,'.....aa../aa..ala../ala.ala../.alahaa../..aaa....',a='33745b',l='7daa76',h='a4cf93')
    grid(12,11,'hlgg..i/..glshi/.lls...',g='abd2c7')
    stamp(15,16,'568d7b','9ac8b4')
    q=(t+14)%24
    if q<12:
        x=12+q//3;y=13+q//3
        paint(x,y,juice['h'] if 2<q<9 else juice['s'])
        if q in (4,5):paint(x+1,y,'c6e7dc')


def orangejuice(t):
    slim()
    grid(10,6,'.aaa./allha/ahlla/alam./.aa..',a='b36626',l='f3ae43',h='f6d387')
    grid(13,10,'lslm./mlms./...l.')
    stamp(15,16,'ad6025','eeb265')
    q=(t+18)%24
    if q<12:
        paint(16-(q//6),12+q//3,juice['s'])
        if 4<=q<9:paint(17-(q//6),12+q//3,juice['l'])


def pineapplejuice(t):
    slim()
    grid(13,3,'...o.../.o.l.o./.loklo./..oko../.fflls./ffsslal/.lsaal./..aa...',o='5e854d',k='557249',l='acb362',a='b59038',s='e7bb46')
    grid(12,10,'hsslsll/.llmm..')
    stamp(15,16,'b28835','e8c66c')
    q=(t+11)%24
    if q<10:
        x=13+q//3
        paint(x,11,juice['h'])
        if 3<=q<8:paint(x-1,12,juice['s'])


def sugar(t):
    low()
    grid(10,7,'....ii..../...ihhi.../..ihhlhi../.ihwhmihb./illhmmhla./..allmla..')
    stamp(15,16,'bc9e92','dfbb9e')
    q=(t+7)%24
    if q<4:paint(14,9,'fcfcf8' if q in (1,2) else 'e6edf2')
    if 6<=q<10:paint(17,11,'f6f7f6' if q in (7,8) else 'e8ebea')


def tomatojuice(t):
    low()
    grid(11,7,'...o.oo./.oko.oo./..kooo../...k.../..sal.../lllmmll.',o='77934b',k='416d41')
    stamp(15,16,'853328','cb6a4b')
    q=(t+21)%24
    if q<12:
        x=12+(q//4)
        paint(x,13,juice['s'] if 3<=q<10 else juice['l'])
        if q in (4,5,6,7):paint(x+1,13,juice['l'])


def marked(short=False):
    # A laboratory caution label; no maker's snout, straw, fruit or foam.
    if short:low()
    else:
        grid(11,7,'.ggggggb./igrgrgrbd/gssssssab/glmmmmmab/blmmmmmab/blmmmmmab/blmmmmmab/blmmmmmab/blmmmmmab/blmmmmmab/blmmmmmab/blmmmmmab/blmmmmmab/blaaaaaad/.iggggbd./..bdkkd..')
    grid(12,12,'kkkykkk/kkyyykk/kyykyyk/kyykyyk/yyyyyyy/yyykyyy/kkkkkkk',k='4c4146',y='d5b679')


def mindbreaker(t):
    marked()
    grid(12,8,'lallala')
    q=(t+6)%24
    if q<12:
        shift=(0,0,1,1,2,2,3,3,2,2,1,0)[q]
        paint(13+shift,10,juice['s'])
        paint(16-shift,11,juice['l'])


def tirizene(t):
    # Both the measure and the label sit on x=15. The liquid moves behind the ink.
    grid(10,8,'..ggggggb../.ihssssssb./glmmmmmmlab/ilmmmmmmmab/glmmmmmmmab/glmmmmmmmab/blmmmmmmmab/blmmmmmmmab/blmmmmmmmab/blmmmmmmmab/blmmmmmmmab/blmmmmmmmab/.baaaaaaad./..igggbbd../...bdkkd...')
    q=(t+4)%24
    # A red wave sinks and pools, evoking loss of stamina.
    if q<19:
        y=9+q*12//19
        for x in range(11,20):
            yy=y+(1 if abs(x-15)<3 else 0)
            if 10<=yy<=19:
                paint(x,yy,'d47b64' if x<16 else 'bc5a51')
            if 11<=yy<=20:
                paint(x,yy-1,'a64941' if x<16 else '903733')
    if 17<=q<20:grid(12,20,'.vvvvv.',v='a2463b' if q<19 else '823132')
    grid(12,12,'kkkykkk/kkyyykk/kyykyyk/kyykyyk/yyyyyyy/yyykyyy/yyyyyyy',k='422f36',y='e0b674')


def tonic(t):
    # The cooler blue and a single twist of peel separate tonic from plain soda.
    slim()
    grid(11,6,'..cssa./.cs..a./.s..a../..cs...',a='899847',c='b0ba5c',s='dbd081')
    stamp(15,17,'427da9','87b8d5')
    # Stagger four rising streams. The two outer ones start beside the mark.
    for x,offset,length,lean in [(14,6,8,1),(16,1,8,-1),(13,5,9,1),(17,8,9,-1)]:
        cycle,age=divmod(t+offset,12)
        if age>=length:continue
        y=8+length-age
        xx=x+(lean if age in (3+cycle%2,4+cycle%2) else 0)
        if y==9:
            paint(xx,y,'e2f5ee')
            paint(xx+(1 if xx<15 else -1),y,'a8d7e8')
        elif y>=17:
            paint(xx,y,'7db4d5')
        else:paint(xx,y,'c2e7ee' if age%3 else '99d6ec')

recipes=[
    (coffee,        '432620 643822 875434 b27e4f d4a77b'),
    (cream,         'af996f d8c89f e4d9b6 eaddbc f0e8d0'),
    (grenadine,     '8b1733 c02a40 d44a4a df6252 eda08a'),
    (limejuice,     '72a95a 9ccc79 b1db8c c6e3aa dcedb6'),
    (menthol,       '4e826f 78aa96 98c3ae abd4c3 c4e4d8'),
    (orangejuice,   'b4531d d77922 e9973c edac50 f2c585'),
    (pineapplejuice,'ba8c27 ddb638 eac952 ecd775 f1e5ab'),
    (sugar,         'aaadb8 cdcfd3 d6d9dc e1e4e7 e8ecec'),
    (tomatojuice,   '731f1d 9c3025 b4462e c4613c d78158'),
    (mindbreaker,   '71241f a03129 b44432 cb6248 e08057'),
    (tirizene,      '4b2d31 6e3031 874043 9a5c54 bf8276'),
    (tonic,         '2c689b 478cc0 69a6ce 87c1df b9d8e6'),
]


def render(index,t):
    global im,juice
    im=Image.new('RGBA',(32,32))
    fn,palette=recipes[index]
    juice=dict(zip('amlsh',palette.split()))
    fn(t)
    return im
