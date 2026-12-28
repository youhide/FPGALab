#!/usr/bin/env python3
"""Turn-by-turn Linux RTL game: each key submits a real controller field.
No emulator-side game simulation produces the image; the Python model is
only an independent state/pixel assertion and the terminal display.
"""
import argparse,os,re,shlex,subprocess,tempfile
from pathlib import Path
from verify_capture import verify
HERE=Path(__file__).resolve().parent
PADS={'U':0x080,'D':0x040,'L':0x020,'R':0x010,'.':0}
MOVE_RE=re.compile(r"MOVE (\d+) x=(\d+) y=(\d+) gem=(\d+),(\d+) score=(\d+)")
def model(move,player,gem,score):
    x,y=player
    if move=='U':y=max(1,y-1)
    if move=='D':y=min(14,y+1)
    if move=='L':x=max(1,x-1)
    if move=='R':x=min(14,x+1)
    if (x,y)==gem:
        score=min(14,score+1);gem=(12,12) if gem[0]==4 else (4,3)
    return (x,y),gem,score
def show(player,gem,score,path):
    print(f"\nGEM RUNNER | score {score:02d} | {path.name}")
    for y in range(16):
        print(''.join('P' if (x,y)==player else '*' if (x,y)==gem else
                      '+' if y==0 and 1<=x<=score else '#' if x in (0,15) or y in (0,15)
                      else '·' for x in range(16)))
def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--moves',help='U/D/L/R or . (idle); omitted = interactive')
    p.add_argument('--output',type=Path,default=Path('captures'))
    args=p.parse_args()
    if args.moves is not None and any(c not in PADS for c in args.moves.upper()):
        p.error('moves must contain only U,D,L,R,.')
    out=args.output.resolve();out.mkdir(parents=True,exist_ok=True)
    with tempfile.TemporaryDirectory(prefix='gem-runner-') as temp:
        t=Path(temp);subprocess.run(['bash',str(HERE/'build.sh'),str(t)],check=True)
        rom=bytes(int(v,16) for v in (t/'game.hex').read_text().split())
        cmd=[os.getenv('VVP','vvp'),*shlex.split(os.getenv('VVP_FLAGS','')),str(t/'game'),
             f'+rom={t/"game.hex"}',f'+capture_dir={out}','+inputs=/dev/stdin']
        proc=subprocess.Popen(cmd,stdin=subprocess.PIPE,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,text=True,bufsize=1)
        try:
            player,gem,score=(2,2),(4,3),0
            def await_capture(name,move_state=None):
                observed=None
                for line in proc.stdout:
                    line=line.strip()
                    m=MOVE_RE.fullmatch(line)
                    if m:observed=tuple(map(int,m.groups()[1:]))
                    if line.startswith('CAPTURE '+name+' '):
                        if move_state is not None and observed!=move_state:
                            raise RuntimeError(f'CPU game state mismatch: {observed} != {move_state}')
                        return
                    if 'FATAL' in line:raise RuntimeError(line)
                raise RuntimeError('simulation stopped before the expected frame')
            await_capture('initial')
            verify(rom,out/'initial.hex',out/'initial.png',player,gem,score);show(player,gem,score,out/'initial.png')
            moves=iter(args.moves.upper()) if args.moves is not None else None
            move_no=0
            while True:
                if moves is not None:
                    try:move=next(moves)
                    except StopIteration:break
                else:
                    try:move=input('Move [U/D/L/R, . idle, Q quit]: ').strip().upper()
                    except EOFError:break
                    move={'W':'U','A':'L','S':'D'}.get(move,move)
                    # D remains DOWN to avoid ambiguous alternate bindings.
                    if move=='Q':break
                    if move not in PADS:print('Use U/D/L/R or W/A/S, . idle.');continue
                player,gem,score=model(move,player,gem,score)
                proc.stdin.write(str(PADS[move])+'\n');proc.stdin.flush()
                move_no+=1;name=f'move-{move_no:03d}'
                await_capture(name,(*player,*gem,score))
                verify(rom,out/(name+'.hex'),out/(name+'.png'),player,gem,score)
                show(player,gem,score,out/(name+'.png'))
            proc.stdin.close()
            for line in proc.stdout:
                if 'FATAL' in line:raise RuntimeError(line)
                if line.startswith('GAME PASS'):print(line.strip())
            if proc.wait()!=0:raise RuntimeError('RTL simulation failed')
        finally:
            if proc.poll() is None:proc.terminate();proc.wait()
if __name__=='__main__':main()
