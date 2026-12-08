"""把背景音乐处理成 App 用的版本：统一到和短视频 App 差不多的响度（约 -10 LUFS）、去掉淡出、做首尾无缝循环；Waking 降半音到 G 大调。"""
# 用法：python3 tools/make_music_loops.py <素材文件夹>   需要 ffmpeg（带 rubberband）、numpy
import numpy as np, subprocess, os, sys
SR=44100
SRC=sys.argv[1].rstrip('/')+'/' if len(sys.argv)>1 else './'
OUT=os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','assets','audio')+'/'
TMP='/tmp/'

def ff(args): subprocess.run(['ffmpeg','-y','-v','error']+args, check=True)
def load(path):
    raw=subprocess.run(['ffmpeg','-v','error','-i',path,'-ac','2','-ar',str(SR),'-f','f32le','-'],capture_output=True,check=True).stdout
    return np.frombuffer(raw,np.float32).reshape(-1,2).astype(np.float64)
def save(x, path, br='160k'):
    tmp=path+'.f32'
    x.astype(np.float32).tofile(tmp)
    ff(['-f','f32le','-ar',str(SR),'-ac','2','-i',tmp,'-codec:a','libmp3lame','-b:a',br,path]); os.remove(tmp)

def body_bounds(x):
    win=SR//2
    r=np.array([np.sqrt(np.mean(x[i:i+win]**2)) for i in range(0,len(x)-win,win)])
    med=np.median(r)
    a=int(np.argmax(r>0.25*med))*win                     # 开头的静音之后
    tail=np.where(r>0.5*med)[0]; b=(int(tail[-1])+1)*win  # 淡出开始之前
    return a, min(b,len(x))

def make_loop(x, xfade_s=4.0):
    a,b=body_bounds(x); X=int(xfade_s*SR)
    head=x[a:a+X]; tail=x[b-X:b]
    t=np.linspace(0,np.pi/2,X)[:,None]
    mix=tail*np.cos(t)+head*np.sin(t)                    # 等功率交叉淡化
    return np.concatenate([x[a+X:b-X], mix]), (a/SR, b/SR)

jobs=[('Sun_Through_The_Window.mp3','music_day.mp3',None),
      ('Waking_Before_The_World.mp3','music_night.mp3',-1)]
for src,dst,semi in jobs:
    path=SRC+src
    if semi:
        shifted=TMP+'shift.wav'
        ff(['-i',path,'-af',f'rubberband=pitch={2**(semi/12):.6f}:pitchq=quality','-ar',str(SR),shifted]); path=shifted
    norm=TMP+'norm.wav'
    ff(['-i',path,'-af','loudnorm=I=-10:TP=-1:LRA=7','-ar',str(SR),norm])   # 和短视频、音乐 App 差不多响
    y,(a,b)=make_loop(load(norm))
    save(y, OUT+dst)
    print(dst, f'kept {a:.1f}s–{b:.1f}s, loop length {len(y)/SR:.1f}s')

# 开花时刻：一次性播放，不循环
ff(['-i',SRC+'The_Gilded_Horizon.mp3','-af','loudnorm=I=-10:TP=-1:LRA=7,afade=t=out:st=55:d=6','-ar',str(SR),'-codec:a','libmp3lame','-b:a','160k',OUT+'music_bloom.mp3'])
print('music_bloom.mp3 done')

# 最后一步：整体再提一点，用限幅器把峰值压在 -1.5 dBFS，得到约 -9 LUFS（响度和音乐起伏之间的折中）。
# 最多大约能到 -7 LUFS：峰值不能超过 0 dBFS，再加音量只会把声音压扁、开始失真。
LOUD_GAIN_DB = 3.8
for name in ('music_day.mp3', 'music_night.mp3', 'music_bloom.mp3'):
    src = OUT + name
    tmp = TMP + 'loud_' + name
    ff(['-i', src, '-af', f'volume={LOUD_GAIN_DB}dB,alimiter=limit=0.84:attack=5:release=80:level=disabled',
        '-ar', str(SR), '-codec:a', 'libmp3lame', '-b:a', '192k', tmp])
    os.replace(tmp, src)
    print(name, 'louder')
