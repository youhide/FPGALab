#!/usr/bin/env python3
"""Convert the actual simulator palette-index capture to a compact SVG."""
import pathlib,sys
pixels=[int(x) for x in pathlib.Path(sys.argv[1]).read_text().split()]
assert len(pixels)==160*120 and all(0<=x<6 for x in pixels)
palette=['#0b1625','#142941','#84f1ff','#fbb77b','#f0f7fc','#536d85']
paths=['']*6
for y in range(120):
    x=0
    while x<160:
        value=pixels[y*160+x]; end=x+1
        while end<160 and pixels[y*160+end]==value:end+=1
        paths[value]+=f'M{x} {y}h{end-x}v1h-{end-x}z'
        x=end
svg=['<svg xmlns="http://www.w3.org/2000/svg" width="640" height="480" viewBox="0 0 160 120" shape-rendering="crispEdges">']
for fill,path in zip(palette,paths):svg.append(f'<path fill="{fill}" d="{path}"/>')
svg.append('</svg>\n')
pathlib.Path(sys.argv[2]).write_text('\n'.join(svg))
