"""check.py VIDEO TRACK: is subtitle TRACK (0: none) on the right pictures of a test video?

Reads the number on each picture (see media.py) and looks for something white below.
Exits with 0 if all is right. A few pictures without it are allowed at the start, because
after a jump into the middle of a line VLC shows it from the next line on."""
import subprocess, sys
import numpy as np
W, H = 640, 360
name, track = sys.argv[1], int(sys.argv[2])
raw = subprocess.run(['ffmpeg', '-v', 'error', '-i', name, '-map', '0:v:0', '-fps_mode', 'passthrough', '-f', 'rawvideo',
                      '-pix_fmt', 'gray', '-s', f'{W}x{H}', '-'], capture_output=True).stdout
f = np.frombuffer(raw, np.uint8)
f = f[:len(f) // (W * H) * W * H].reshape(-1, H, W)
if not len(f):
    sys.exit('no video')
number = sum((f[:, 10:30, b * 40 + 10:b * 40 + 30].mean((1, 2)) > 120).astype(int) << b for b in range(12))
shown = (f[:, 200:] > 190).sum((1, 2)) > 60
garbage = int((number >= 1000).sum())
t = number / 25
expected = np.zeros(len(t), bool) if track == 0 else (t % 3 >= track) & (t % 3 < track + 1) & (t < 39)
missing, extra = np.flatnonzero(expected & ~shown), np.flatnonzero(shown & ~expected)
start = len(missing) and missing[-1] < 25 and number[0] > 0
ok = not garbage and not len(extra) and (not len(missing) or start) and np.diff(number).max(initial=1) <= 2
print(f'{"ok " if ok else "BAD"} {len(f)} pictures, {t[0]:.2f} s to {t[-1] + .04:.2f} s, with subtitle {shown.sum()}, '
      f'missing {len(missing)}, extra {len(extra)}, unreadable {garbage}')
sys.exit(1 if not ok or t[-1] < 39.6 else 0)
