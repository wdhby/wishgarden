"""把 Gemini 生成的地块图处理成 App 用的规格：宽 1080，上下用原图底色补到 1080×2340（手机竖屏），接缝柔化。

用法：python3 tools/prep_images.py <素材文件夹>
素材文件夹里应有：第 1 阶段.jpeg … 第 5 阶段.jpeg、第 1 阶段夜晚.jpeg … 第 5 阶段夜晚.jpeg、花园白天.jpeg、花园夜晚.jpeg
需要：pip install pillow numpy
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image

TW, TH = 1080, 2340
OUT = Path(__file__).resolve().parent.parent / 'assets' / 'images'


def pad_to_phone(src: Path, dst: Path):
    im = Image.open(src).convert('RGB')
    w, h = im.size
    im = im.resize((TW, round(h * TW / w)), Image.LANCZOS)
    a = np.asarray(im).astype(float)
    h2 = min(a.shape[0], TH)
    a = a[:h2]
    top = np.median(a[:12].reshape(-1, 3), axis=0)
    bot = np.median(a[-12:].reshape(-1, 3), axis=0)
    canvas = np.zeros((TH, TW, 3))
    pad = (TH - h2) // 2
    canvas[:pad] = top
    canvas[pad + h2:] = bot
    canvas[pad:pad + h2] = a
    for k in range(60):
        t = k / 60
        if pad > 0:
            canvas[pad + k] = a[k] * t + top * (1 - t)
        if pad + h2 < TH:
            canvas[pad + h2 - 1 - k] = a[h2 - 1 - k] * t + bot * (1 - t)
    Image.fromarray(canvas.clip(0, 255).astype(np.uint8)).save(dst, quality=84, optimize=True, progressive=True)


def main():
    src = Path(sys.argv[1])
    OUT.mkdir(parents=True, exist_ok=True)
    for i in range(1, 6):
        for name, kind in ((f'第 {i} 阶段.jpeg', 'day'), (f'第 {i} 阶段夜晚.jpeg', 'night')):
            if (src / name).exists():
                pad_to_phone(src / name, OUT / f'plot_{kind}_{i}.jpg')
                print('ok', name)
    for name, dst in (('花园白天.jpeg', 'garden_day.jpg'), ('花园夜晚.jpeg', 'garden_night.jpg')):
        if (src / name).exists():
            im = Image.open(src / name).convert('RGB')
            im.resize((TW, round(im.size[1] * TW / im.size[0])), Image.LANCZOS).save(OUT / dst, quality=84, optimize=True)
            print('ok', name)


if __name__ == '__main__':
    main()
