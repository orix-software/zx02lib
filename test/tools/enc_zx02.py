# Minimal greedy zx02 encoder for tests (window W)
import sys, random
def encode(data, W=256):
    out=bytearray(); st={'pos':0,'used':8}
    def bit(b):
        if st['used']==8: st['pos']=len(out); out.append(0); st['used']=0
        if b: out[st['pos']] |= 0x80>>st['used']
        st['used']+=1
    def elias(v, skipfirst=False):
        bits=bin(v)[3:]; first=True
        for b in bits:
            if not(first and skipfirst): bit(1)
            first=False; bit(int(b))
        if not(first and skipfirst): bit(0)
    def first_flag(v): return 1 if v>1 else 0
    i=0; last=1; prev=None; lits=bytearray()
    def flush_lits():
        nonlocal prev
        if not lits: return
        assert len(lits)<=256 and prev!='lit'
        if prev is not None: bit(0)
        elias(len(lits)); out.extend(lits); lits.clear(); prev='lit'
    while i<len(data):
        best=(0,0)
        for off in range(1,min(W,i)+1):
            l=0
            while i+l<len(data) and l<256 and data[i+l]==data[i+l-off]: l+=1
            if l>best[0] or (l==best[0] and off==last): best=(l,off)
        l,off=best
        if l>=2 or (l>=1 and off==last and (lits or prev=='lit')):
            flush_lits()
            if prev=='lit' and off==last:
                bit(0); elias(l)
            else:
                bit(1); o=off-1; h=(o>>8)*2+((o>>7)&1)+1
                elias(h); out.append(((o&0x7f)<<1)|first_flag(l-1)); elias(l-1, True)
            last=off; prev='match'; i+=l
        else:
            lits.append(data[i]); i+=1
            if len(lits)==256 and i<len(data): raise SystemExit("literal run > 256")
    flush_lits(); bit(1); elias(256)
    return bytes(out)
if __name__=='__main__':
    W=int(sys.argv[3]) if len(sys.argv)>3 else 256
    open(sys.argv[2],'wb').write(encode(open(sys.argv[1],'rb').read(),W))
