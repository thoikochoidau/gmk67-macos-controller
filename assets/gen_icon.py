#!/usr/bin/env python3
import sys

def rr(x,y,w,h,r,fill):
    return f'<rect x="{x:.2f}" y="{y:.2f}" width="{w:.2f}" height="{h:.2f}" rx="{r:.2f}" ry="{r:.2f}" fill="{fill}"/>'

P = []
P.append('<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="1024" viewBox="0 0 1024 1024">')
P.append('<rect x="100" y="100" width="824" height="824" rx="185" ry="185" fill="#000"/>')
# apple body
P.append('''<path fill="#fff" d="
  M 512 362
  C 490 302, 450 286, 406 302
  C 350 320, 298 374, 290 456
  C 282 542, 300 632, 352 692
  C 392 738, 452 744, 500 714
  C 508 709, 516 709, 524 714
  C 572 744, 632 738, 672 692
  C 724 632, 742 542, 734 456
  C 726 374, 674 320, 618 302
  C 574 286, 534 302, 512 362 Z"/>''')
# bite
P.append('<circle cx="750" cy="432" r="74" fill="#000"/>')
# leaf
P.append('''<path fill="#fff" d="
  M 514 352
  C 542 300, 588 272, 612 266
  C 614 296, 600 342, 560 360
  C 544 367, 526 364, 514 352 Z"/>''')

# ---- keyboard ----
case_w, case_h, case_r = 316, 170, 20
case_x0 = 512 - case_w/2
case_y0 = 464
P.append(rr(case_x0, case_y0, case_w, case_h, case_r, "#000"))
p = 16
ix0, iy0 = case_x0+p, case_y0+p
iw, ih = case_w-2*p, case_h-2*p
rows, gap = 5, 6
row_h = (ih - gap*(rows-1))/rows
cols = 11
key_w = (iw - gap*(cols-1))/cols
key_r = 3.4

def key(x,y,w,h): return rr(x,y,w,h,key_r,"#fff")

for r in range(rows):
    y = iy0 + r*(row_h+gap)
    if r == rows-1:
        xcur = ix0
        for k in range(3):                      # left mods
            P.append(key(xcur,y,key_w,row_h)); xcur += key_w+gap
        sb_w = key_w*4 + gap*3                   # spacebar
        P.append(key(xcur,y,sb_w,row_h)); xcur += sb_w+gap
        for k in range(2):                       # right mods
            P.append(key(xcur,y,key_w,row_h)); xcur += key_w+gap
        remain = ix0+iw - xcur                    # arrows (stacked)
        if remain > key_w*0.5:
            hh=(row_h-3)/2
            P.append(key(xcur,y,remain,hh))
            P.append(key(xcur,y+hh+3,remain,hh))
    else:
        for c in range(cols):
            if r==0 and c>=cols-1:               # leave corner for knob
                continue
            x = ix0 + c*(key_w+gap)
            P.append(key(x,y,key_w,row_h))

# knob: prominent inline rotary dial in the top-right cell
knob_cx = ix0 + iw - key_w*0.5
knob_cy = iy0 + row_h*0.5
knob_r  = row_h*0.92
P.append(f'<circle cx="{knob_cx:.2f}" cy="{knob_cy:.2f}" r="{knob_r:.2f}" fill="#fff"/>')
P.append(f'<circle cx="{knob_cx:.2f}" cy="{knob_cy:.2f}" r="{knob_r*0.55:.2f}" fill="#000"/>')
# radial tick mark
P.append(f'<rect x="{knob_cx-2.3:.2f}" y="{knob_cy-knob_r*0.55:.2f}" width="4.6" height="{knob_r*0.55:.2f}" rx="2" fill="#fff"/>')

P.append('</svg>')
open(sys.argv[1],'w').write("\n".join(P))
print("wrote", sys.argv[1])
