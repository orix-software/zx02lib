# Reference zx02 decoder, same logic as zx02lib.s (8-bit elias, 256-byte window check)
import sys
def decode(data):
    src=iter(data); out=bytearray(); st={'bitr':0x80}
    def byte():
        try: return next(src)
        except StopIteration: raise SystemExit("ERR_READ")
    def getbit():
        b=st['bitr']; c=(b>>7)&1; b=(b<<1)&0xff
        if b==0:
            v=byte(); b=((v<<1)|1)&0xff; c=(v>>7)&1  # rol with C=1
        st['bitr']=b; return c
    def elias(x=1, first=None):
        c = first if first is not None else getbit()
        while c:
            x=((x<<1)|getbit())&0xff; c=getbit()
        return x
    offset=1; maxoff=0
    while True:
        n=elias() or 256
        for _ in range(n): out.append(byte())
        if getbit()==0:
            n=elias() or 256
            for _ in range(n): out.append(out[-offset])
            if getbit()==0: continue
        while True:  # new offset
            h=elias()
            if h==0: return out, maxoff
            hi=(h-1)>>1; lo=byte(); c=lo&1
            offset=hi*256+(((h-1)&1)<<7|lo>>1)+1; maxoff=max(maxoff,offset)
            n=elias(1,c); n=(n+1)&0xff or 256
            for _ in range(n): out.append(out[-offset])
            if getbit()==0: break
out,m=decode(open(sys.argv[1],'rb').read())
print(len(out),"bytes, max offset",m)
if len(sys.argv)>2: open(sys.argv[2],'wb').write(out)
