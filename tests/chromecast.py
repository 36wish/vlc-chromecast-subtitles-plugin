#!/usr/bin/env python3
"""Stands in for a Chromecast: chromecast.py PORT OUTDIR CERTDIR [SPEED] [REFUSE]

Speaks enough of the Chromecast protocol for VLC to cast to it, and saves each video that
VLC sends as OUTDIR/1.mkv, 2.mkv and so on, with what happened in OUTDIR/log.
SPEED: how much faster than real time it "plays". REFUSE: how many videos it refuses first."""
import socket,ssl,struct,sys,threading,json,time,urllib.request,os,subprocess
port,out,certs=int(sys.argv[1]),sys.argv[2],sys.argv[3]; os.makedirs(out,exist_ok=True)
speed=float(sys.argv[4]) if len(sys.argv)>4 else 1.0
failfirst=int(sys.argv[5]) if len(sys.argv)>5 else 0
BUF=float(os.environ.get('BUF','6'))
T0=time.time()
def log(*a): print("%7.2f"%(time.time()-T0),*a,file=open(out+'/log','a'),flush=True)
def vi(n):
    b=b''
    while n>127: b+=bytes([n&127|128]); n>>=7
    return b+bytes([n])
def rv(b,i):
    n=s=0
    while 1:
        n|=(b[i]&127)<<s; s+=7; i+=1
        if not b[i-1]&128: return n,i
def dec(b):
    i=0;d={}
    while i<len(b):
        k,i=rv(b,i)
        if k&7==0: d[k>>3],i=rv(b,i)
        else:
            n,i=rv(b,i); d[k>>3]=b[i:i+n]; i+=n
    return d
def fld(k,v): v=v.encode() if isinstance(v,str) else v; return vi(k<<3|2)+vi(len(v))+v
class C:
    def __init__(s,c): s.c=c; s.l=threading.Lock(); s.sess=0; s.state='IDLE'; s.reason=''; s.base=0; s.t=0; s.app=False
    def send(s,ns,dst,p,binary=False):
        m=vi(8)+vi(0)+fld(2,'receiver-0' if 'media' not in ns else 'web-1')+fld(3,dst)+fld(4,ns)+vi(5<<3)+vi(int(binary))+fld(7 if binary else 6,p)
        with s.l:
            try: s.c.sendall(struct.pack('>I',len(m))+m)
            except OSError as e: log('send',e)
    def rx(s,n):
        b=b''
        while len(b)<n:
            x=s.c.recv(n-len(b))
            if not x: raise EOFError
            b+=x
        return b
    def cur(s): return s.base+(time.time()-s.t)*speed if s.state=='PLAYING' else s.base
    def ms(s,rid=0):
        st=dict(mediaSessionId=s.sess,playerState=s.state,currentTime=round(s.cur(),3))
        if s.state=='IDLE' and s.reason: st['idleReason']=s.reason
        s.send('urn:x-cast:com.google.cast.media','*',json.dumps(dict(type='MEDIA_STATUS',status=[st],requestId=rid)))
    def rs(s,rid):
        apps=[dict(appId='CC1AD845',transportId='web-1',displayName='x')] if s.app else []
        s.send('urn:x-cast:com.google.cast.receiver','*',json.dumps(dict(type='RECEIVER_STATUS',requestId=rid,status=dict(applications=apps))))
    def play(s,sess,url,rid):
        fn=f'{out}/{sess}.mkv'; n=0; tail=b''; ct=0
        def end():
            try: d=float(subprocess.run(['ffprobe','-v','error','-show_entries','packet=pts_time','-of','csv=p=0',fn],capture_output=True,text=True).stdout.replace(',','').split()[-1])
            except Exception as e: d=0; log('probe',e)
            log('session',sess,'complete, last pts',d)
            while s.sess==sess and s.state!='IDLE' and s.cur()<d: time.sleep(.02)
            if s.sess==sess and s.state!='IDLE': s.base=d; s.state='IDLE'; s.reason='FINISHED'; log('session',sess,'finished'); s.ms()
        try:
            r=urllib.request.build_opener(urllib.request.ProxyHandler({})).open(url,timeout=60); f=open(fn,'wb')
            log('session',sess,'http',r.status,r.headers.get('content-type'))
            while s.sess==sess and s.state!='IDLE':
                b=r.read1(65536)
                if not b: break
                f.write(b); f.flush(); n+=len(b); tail+=b
                k=tail.rfind(b'\x1f\x43\xb6\x75')
                if k>=0 and len(tail)>k+30:
                    q=k+13 if tail[k+7]==0xbf else k+7
                    if tail[q]==0xe7: z=tail[q+1]&15; ct=int.from_bytes(tail[q+2:q+2+z],'big')/1000
                    tail=tail[k+30:]
                while s.sess==sess and s.state in('PLAYING','PAUSED') and ct>s.cur()+BUF: time.sleep(.01)
                if n>30000 and s.state=='LOADING' and s.sess==sess:
                    s.state='PLAYING'; s.t=time.time(); s.base=0; log('session',sess,'playing'); s.ms(rid)
            f.close(); log('session',sess,'bytes',n)
        except Exception as e: log('session',sess,'http error',e)
        if s.sess==sess and s.state=='LOADING' and n==0: s.state='IDLE'; s.reason='ERROR'; s.ms(rid); return
        if s.state=='LOADING' and s.sess==sess: s.state='PLAYING'; s.t=time.time(); s.base=0; s.ms(rid)
        if s.sess==sess: end()
    def run(s):
        global failfirst
        while 1:
            m=dec(s.rx(struct.unpack('>I',s.rx(4))[0])); ns=m[4].decode()
            if 'deviceauth' in ns: s.send(ns,'sender-vlc',fld(2,fld(1,b'x')+fld(2,b'y')),True); continue
            j=json.loads(m[6]); t=j['type']; rid=j.get('requestId',0)
            if t!='GET_STATUS' and t!='PONG' : log('<-',m[6].decode()[:300])
            if t=='PING': s.send(ns,'sender-vlc','{"type":"PONG"}')
            elif t=='LAUNCH': s.app=True; s.rs(rid)
            elif t=='GET_STATUS': s.ms(rid) if 'media' in ns else s.rs(rid)
            elif t=='LOAD':
                if s.sess and s.state!='IDLE': s.reason='INTERRUPTED'; s.state='IDLE'
                s.sess+=1; s.reason=''
                if failfirst>0:
                    failfirst-=1; s.state='IDLE'; log('refusing'); s.send(ns,'*',json.dumps(dict(type='LOAD_FAILED',requestId=rid))); continue
                s.state='LOADING'
                threading.Thread(target=s.play,args=(s.sess,j['media']['contentId'],rid),daemon=True).start()
            elif t=='PAUSE': s.base=s.cur(); s.state='PAUSED'; s.ms(rid)
            elif t=='PLAY': s.t=time.time(); s.state='PLAYING'; s.ms(rid)
            elif t=='STOP': log('stopped at',s.cur()); s.base=s.cur(); s.state='IDLE'; s.reason='CANCELLED'; s.ms(rid)
def hb(c):
    while 1: time.sleep(4); c.send('urn:x-cast:com.google.cast.tp.heartbeat','*','{"type":"PING"}')
x=ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER); x.load_cert_chain(certs+'/cert.pem',certs+'/key.pem')
l=socket.socket(); l.setsockopt(socket.SOL_SOCKET,socket.SO_REUSEADDR,1); l.bind(('127.0.0.1',port)); l.listen(5); log('ready')
def serve(k):
    try: c=C(x.wrap_socket(k,server_side=True)); log('connected'); threading.Thread(target=hb,args=(c,),daemon=True).start(); c.run()
    except Exception as e: log('closed',type(e).__name__,e)
while 1: threading.Thread(target=serve,args=(l.accept()[0],),daemon=True).start()
