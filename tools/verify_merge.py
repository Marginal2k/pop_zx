"""Check that src/game.asm + src/game_part.asm, resolved for each LVL, give back
exactly the 13 original (protection-stripped) PRn / PARTn sources."""
import os, re, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import make_src as M
def resolve(lines, lvl):
    out = []; stack = []
    for l in lines:
        m = re.match(r'^    IF (.*)$', l)
        if m:
            stack.append(eval(m.group(1).replace('||', ' or ').replace('&&', ' and '), {'LVL': lvl})); continue
        if l == '    ELSE': stack[-1] = not stack[-1]; continue
        if l == '    ENDIF': stack.pop(); continue
        if all(stack): out.append(l)
    return out
def body(rel):
    L = open(os.path.join(M.SRC, rel), encoding='utf-8').read().split('\n')[:-1]
    return L[8:] if rel == 'game.asm' else L[7:]
ksym = M.kernel_syms(); bad = 0
g = body('game.asm'); gp = body('game_part.asm')
# lines added by hand after the merge (torch flame data at 39450)
ADDED = ('; Torch flame', '; from 39450', 'FIREGFX EQU', '        ORG     FIREGFX', '        INCBIN  "fire.bin"')
g = [l for l in g if not l.startswith(ADDED)]
# sound hooks added by hand (snd.asm): whole lines, and the entry vectors at 29300
SOUND = {'        CALL    SFXSPKD', '        CALL    SFXCHMD', '        CALL    SFXBLAD', '        CALL    SFXDCLS', '        CALL    Z,SFXFALL',
         '        CALL    SFXSPR', '        CALL    SFXKHUR', '        CALL    SFXBUMP', '        CALL    SFXSLAM',
         '        CALL    SFXGATE', '        CP      2', '        CALL    Z,SFXDOOR', '        JP      PRGGO',
         '        JP      SFXBTN          ; SNDV_BTN_DN: floor button pressed (called by the kernel)',
         '        RET                     ; SNDV_BTN_UP: floor button released', '        DEFS    2,0',
         '        INCLUDE "snd.inc"', '        INCLUDE "sfx_ids.inc"', '        INCLUDE "snd.asm"'}
RELABEL = {'ENDFAL  CALL    SFXLAND': None, 'NOPENF  CALL    SFXCRSH': None, 'RFALL   CALL    SFXLOO3': None, 'GODRINK CALL    SFXDRNK': None,
           'GOREADY CALL    SFXDRAW': None, 'GOKICK  CALL    SFXSWNG': None, 'TOTOP   CALL    SFXGRAB': None, 'ERISE   CALL    SFXSKEL': None,
           'MKMN    CALL    SFXMIRR': None, 'PRGGO   DI': '        DI', 'EWOUN   CALL    SFXGHUR': None, 'EBLKED  CALL    SFXCLSH': None, 'FFOUND  CALL    SFXLOOS': None}
def unsound(L):
    out = []; pend = None
    for l in L:
        if l in SOUND and not (l == '        CP      2' and False): 
            if l == '        CP      2' and not (out and out[-1].endswith(('LD      (EOPEN),A', 'LD      (HEI),A'))): out.append(l)
            continue
        if l in RELABEL:
            if RELABEL[l]: out.append(RELABEL[l])
            else: pend = l.split()[0]
            continue
        if pend:
            l = pend + l[len(pend):] if l.startswith(' ' * 8) else l
            l = pend.ljust(8) + l[8:]; pend = None
        out.append(l)
    return out
g = unsound(g); gp = unsound(gp)
for n in range(1, 14):
    L = M.symbolize_disk(M.strip_protection(M.load(M.COM, 'PR%d' % n), 'PR%d' % n), 'x', [])
    exp = []
    for l in L:
        if re.match(r'^\s+INCLUDE\s+"ABLOCK1.asm"', l): exp += ['        INCLUDE "kernel_api.inc"', '        INCLUDE "disk.inc"']
        elif re.match(r'^\s+INCLUDE\s+"PART\d+.asm"', l): exp.append('        INCLUDE "game_part.asm"')
        elif re.match(r'^\s+INCLUDE\s+"LEVEL\d+.asm"', l): exp.append('        INCLUDE "levels/level%02d.asm"' % n)
        else: exp.append(l)
    while exp and not exp[-1].strip(): exp.pop()
    # hand edit after the merge: the screen without its last sector is a block of its own
    for i in range(len(exp) - 1):
        if exp[i].endswith('LD      DE,D_LOADING') and exp[i + 1].endswith('LD      BC,(N_LOADING-1)*256+5'):
            exp[i] += '26'; exp[i + 1] = '        LD      BC,N_LOADING26*256+5'
    got = resolve(g, n)
    P = M.load(M.COM, 'PART%d' % n)
    P = [l.replace('LD      IX,STL', 'LD      IX,STL+10       ; as on the master disk (source said STL)') if n == 13 and l == '        LD      IX,STL' else l for l in P]
    P = M.drop_kernel_equs(P, ksym, set(), 'x', [])
    gotp = resolve(gp, n)
    ok = got == exp and gotp == P
    bad += not ok
    print('level %2d: game.asm %s, game_part.asm %s' % (n, 'OK' if got == exp else 'DIFF', 'OK' if gotp == P else 'DIFF'))
sys.exit(bad)
