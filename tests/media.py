"""Makes the test videos in the folder media/ of the current folder.

40 s at 25 pictures a second. The top of each picture has its number as black and white
blocks, and a subtitle shows for 1 s every 3 s (track 1 from 1 s, track 2 from 2 s), so
check.py can tell for each picture if the right subtitle is on it."""
import os; os.makedirs("media",exist_ok=True)
import subprocess,sys,numpy as np
rs=np.random.RandomState(1)
W,H,F,D=640,360,25,40
p=subprocess.Popen(f"ffmpeg -v error -y -f rawvideo -pix_fmt gray -s {W}x{H} -r {F} -i - -f lavfi -i sine=440:r=48000:d={D} -shortest -c:v libx264 -preset veryfast -crf 20 -g 50 -bf 2 -pix_fmt yuv420p -c:a aac -ac 2 media/base.mkv".split(),stdin=subprocess.PIPE)
for n in range(D*F):
    f=np.full((H,W),90,np.uint8)
    f[:,:]=(80+20*np.sin(np.arange(W)/40+n/10)).astype(np.uint8)
    for b in range(12): f[:40,b*40:(b+1)*40]=220 if n>>b&1 else 20
    f[45:190]=rs.randint(60,140,(145,W),np.uint8)
    p.stdin.write(f.tobytes())
p.stdin.close();p.wait()
def ts(t,s=','): return "%02d:%02d:%02d%s%03d"%(t//3600,t//60%60,int(t)%60,s,round(t%1*1000))
L=[(3*k+1,3*k+2) for k in range(D//3)]
open('media/s.srt','w').write(''.join(f"{i+1}\n{ts(a)} --> {ts(b)}\nLine number {i} MMMM\n\n" for i,(a,b) in enumerate(L)))
L2=[(3*k+2,3*k+3) for k in range(D//3)]
open('media/s2.srt','w').write(''.join(f"{i+1}\n{ts(a)} --> {ts(b)}\nSecond track {i} WWWW\n\n" for i,(a,b) in enumerate(L2)))
FONT=next(f for f in ("/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf","/System/Library/Fonts/Supplemental/Arial.ttf") if os.path.exists(f))
r=lambda c:subprocess.check_call(c,shell=True)
q="ffmpeg -v error -y -i media/base.mkv "
r(q+"-i media/s.srt -i media/s2.srt -map 0 -map 1 -map 2 -c copy -c:s srt -disposition:s:0 default media/srt.mkv")
r(q+"-i media/s.srt -map 0 -map 1 -c copy -c:s ass -disposition:s:0 default -attach "+FONT+" -metadata:s:t mimetype=application/x-truetype-font media/ass.mkv")
r(q+"-i media/s.srt -map 0 -map 1 -c copy -c:s mov_text -disposition:s:0 default media/tx3g.mp4")

# a picture subtitle (PGS), a white box at the same times as track 1
import struct
W,H=640,360; w,h=200,40
def seg(t,typ,d): return b'PG'+struct.pack('>IIBH',int(t*90000),0,typ,len(d))+d
def pcs(n,state,objs):
    d=struct.pack('>HHBHBBBB',W,H,0x10,n,state,0,0,len(objs))
    for o in objs: d+=struct.pack('>HBBHH',0,0,0,220,280)
    return d
pds=bytes([0,0])+bytes([0,16,128,128,0])+bytes([1,235,128,128,255])
line=b'\x00'+bytes([0xC0|(w>>8) if w>63 else 0x80|w])+(bytes([w&255]) if w>63 else b'')+b'\x01'+b'\x00\x00'
rle=line*h
ods=struct.pack('>HBB',0,0,0xC0)+(len(rle)+4).to_bytes(3,'big')+struct.pack('>HH',w,h)+rle
wds=struct.pack('>BBHHHH',1,0,220,280,w,h)
o=b'';n=0
for k in range(13):
    a=3*k+1
    o+=seg(a,0x16,pcs(n,0x80,[1]))+seg(a,0x17,wds)+seg(a,0x14,pds)+seg(a,0x15,ods)+seg(a,0x80,b''); n+=1
    o+=seg(a+1,0x16,pcs(n,0,[]))+seg(a+1,0x17,wds)+seg(a+1,0x80,b''); n+=1
open('media/s.sup','wb').write(o)

r(q+"-itsoffset 1 -i media/s.sup -map 0 -map 1 -c copy media/pgs.mkv")
r(q+"-fix_sub_duration -itsoffset 1 -i media/s.sup -map 0 -map 1 -c:v copy -c:a copy -c:s dvbsub -f mpegts media/dvb.ts")
r("ffmpeg -v error -y -i media/base.mkv -c:v mpeg2video -q:v 3 -c:a ac3 media/mpeg2.mkv")
