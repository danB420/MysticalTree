import numpy as np, scipy.signal as sg, scipy.io.wavfile as wf, os, sys
SR=44100; rng=np.random.default_rng(7)
def t(d): return np.arange(int(SR*d))/SR
def env(d,a=0.005,dec=0.2):
    x=t(d); e=np.minimum(x/a,1.0)*np.exp(-np.maximum(x-a,0)/dec); return e
def fade(s,ms=15):
    n=int(SR*ms/1000); s[-n:]*=np.linspace(1,0,n); return s
def noise(d): return rng.standard_normal(int(SR*d))
def bp(x,lo,hi,o=2): b,a=sg.butter(o,[lo/(SR/2),hi/(SR/2)],'band'); return sg.lfilter(b,a,x)
def lp(x,f,o=2): b,a=sg.butter(o,f/(SR/2)); return sg.lfilter(b,a,x)
def hp(x,f,o=2): b,a=sg.butter(o,f/(SR/2),'high'); return sg.lfilter(b,a,x)
def sweep_noise(d,f0,f1,q=0.35):
    # time-varying bandpass via STFT-ish block filtering
    x=noise(d); out=np.zeros_like(x); B=512
    for i in range(0,len(x),B):
        k=i/len(x); f=f0*(f1/f0)**k
        seg=x[max(0,i-2048):i+B]; y=bp(seg,f*(1-q),f*(1+q))
        out[i:i+B]=y[-len(x[i:i+B]):]
    return out
def bell(f,d,dec=0.4,amp=1.0,inh=(1,2.76,5.4,8.93),w=(1,.45,.22,.1)):
    x=t(d); s=sum(wi*np.sin(2*np.pi*f*h*x)*np.exp(-x/(dec/(1+j*0.8))) for j,(h,wi) in enumerate(zip(inh,w)))
    return amp*s*np.minimum(x/0.002,1)
def glass(f,d,dec=0.25): return bell(f,d,dec,inh=(1,2.0,3.01,4.2),w=(1,.3,.12,.05))
def fm(f,d,ratio=3.5,idx=2.0,dec=0.2):
    x=t(d); m=idx*np.exp(-x/(dec*0.6))*np.sin(2*np.pi*f*ratio*x); return np.sin(2*np.pi*f*x+m)*env(d,0.003,dec)
def pluck(f,d,damp=0.996):
    N=int(SR/f); buf=lp(rng.uniform(-1,1,N),3000); out=np.zeros(int(SR*d))
    for i in range(len(out)):
        out[i]=buf[i%N]; buf[i%N]=damp*0.5*(buf[i%N]+buf[(i+1)%N])
    return out
def reverb(s,dur=1.2,mix=0.25,dec=0.35,hi=6000):
    ir=lp(noise(dur),hi)*np.exp(-t(dur)/dec); ir/=np.sqrt((ir**2).sum())
    w=sg.fftconvolve(s,ir)[:len(s)+len(ir)-1]
    d=np.concatenate([s,np.zeros(len(ir)-1)])
    return (1-mix)*d+mix*w
def mix(*parts,length=None):
    L=length or max(len(p[1])+int(p[0]*SR) for p in parts); o=np.zeros(L)
    for off,s,g in parts:
        s=s.copy(); m=min(len(s)//3,int(SR*0.04)); s[-m:]*=np.linspace(1,0,m)**2
        i=int(off*SR); n=min(len(s),L-i); o[i:i+n]+=g*s[:n]
    return o
def trim(s,thr=3e-3):
    idx=np.where(np.abs(s)>thr*np.abs(s).max())[0]; return s[:idx[-1]+1]
def out(name,s,peak=-3.0):
    s=trim(s); s=s/np.abs(s).max()*10**(peak/20); s=fade(s,20)
    wf.write(f"/tmp/synth/out/{name}.wav",SR,(s*32767).astype(np.int16)); print(name,round(len(s)/SR,2),"s")

import os
PENTA=[880,987.8,1108.7,1318.5,1480,1760,1975.5,2217.5,2637,2960]
OUT=os.environ.get('OUT','/tmp/sp/out'); os.makedirs(OUT,exist_ok=True)
def save(name,s,peak=-3.0):
    s=trim(s,2e-3); s=s/np.abs(s).max()*10**(peak/20); s=fade(s,25)
    wf.write(f"{OUT}/{name}.wav",SR,(s*32767).astype(np.int16)); print(name,round(len(s)/SR,2))
def airy(d,f0,f1,shape=1.5,q=0.45):
    x=t(d); e=np.sin(np.pi*np.clip(x/d,0,1))**shape
    return sweep_noise(d,f0,f1,q)*e
def shimmer(d,f,dec=0.12,det=1.006): return glass(f,d,dec)+0.7*glass(f*det,d,dec)
def thud(f0,f1,dec,d=0.25):
    x=t(d); f=f1+(f0-f1)*np.exp(-x/0.018); return np.sin(2*np.pi*np.cumsum(f)/SR)*env(d,0.0015,dec)
def sat(x,drive=2.5): return np.tanh(drive*x)/np.tanh(drive)
def snap(d=0.012,lo=2500,hi=7000): return bp(noise(d),lo,hi)*env(d,0.0003,0.0025)
def crunch(d=0.07,lo=250,hi=2500,dec=0.018): return sat(bp(noise(d),lo,hi)*env(d,0.0005,dec)*3,3)
def sub(f0=160,f1=55,dec=0.08,d=0.3): return thud(f0,f1,dec,d)
def N(s): return s/np.abs(s).max()
def ghost(f,d,dec=0.15):
    x=t(d); e=env(d,0.01,dec)
    return (bp(noise(d),f*0.9,f*1.1,2)*2+bp(noise(d),f*2.4,f*2.7,2)+0.6*np.sin(2*np.pi*f/2*x))*e
def tone(f,d,a=0.005,dec=0.3,harm=(1,.3,.1)):
    x=t(d); return sum(h*np.sin(2*np.pi*f*(k+1)*x) for k,h in enumerate(harm))*env(d,a,dec)
def glide(f0,f1,d,curve=0.05):
    x=t(d); f=f1+(f0-f1)*np.exp(-x/curve); return np.sin(2*np.pi*np.cumsum(f)/SR)
def formant(src,fs,bw=0.12):
    return sum(g*bp(src,f*(1-bw),f*(1+bw),2) for f,g in fs)
def pulse(f,d,vib=0,vr=6,duty=0.3):
    x=t(d); fr=f*(1+vib*np.sin(2*np.pi*vr*x)) if np.isscalar(f) else f
    ph=np.cumsum(fr)/SR%1.0; return (ph<duty).astype(float)-duty
