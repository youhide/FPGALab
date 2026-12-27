#!/usr/bin/env python3
"""Render the actual 640x480 palette-index RTL output compactly."""
import pathlib,sys,colorsys
pixels=list(map(int,pathlib.Path(sys.argv[1]).read_text().split()))
assert len(pixels)==640*480 and all(0<=v<16 for v in pixels)
palette=['#%02x%02x%02x'%tuple(round(c*255) for c in colorsys.hsv_to_rgb(i/16,0.65,0.86)) for i in range(16)]
svg=['<svg xmlns="http://www.w3.org/2000/svg" width="640" height="480" viewBox="0 0 640 480" shape-rendering="crispEdges">']
y=0
while y<480:
 row=pixels[y*640:(y+1)*640];end_y=y+1
 while end_y<480 and pixels[end_y*640:(end_y+1)*640]==row:end_y+=1
 x=0
 while x<640:
  v=row[x];end_x=x+1
  while end_x<640 and row[end_x]==v:end_x+=1
  svg.append(f'<rect x="{x}" y="{y}" width="{end_x-x}" height="{end_y-y}" fill="{palette[v]}"/>')
  x=end_x
 y=end_y
svg.append('</svg>\n')
pathlib.Path(sys.argv[2]).write_text('\n'.join(svg))
