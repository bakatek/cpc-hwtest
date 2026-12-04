#!/usr/bin/env python3
"""Morceau de test pour OPLPLAY (carte Willy, OPL3) : écrit oplsong.inc (db pour RASM).

Musique originale (écrite pour ce test) : boucle de 8 mesures do - la m - fa - sol,
mélodie, accords, basse, et un écho de la mélodie à droite sur le banc 1 de l'OPL3
(registres &1xx, sortie stéréo par les bits 4-5 de &C0).

Format, un pas = une trame (50 Hz, attente du VSYNC par le lecteur) :
  n (1-127) puis n x (banc, registre, valeur) : écritures, sans avancer dans le temps
  &80 | k (k = 1-127) : attendre k trames
  0 : fin (le lecteur reprend au début de la boucle)
Le bloc d'initialisation (avant « oplsong_loop ») n'est joué qu'une fois.
"""
import sys

EIGHTH = 12                      # trames par croche (125 à la noire)
BAR = 8 * EIGHTH

def fnum(m):
    f = 440.0 * 2 ** ((m - 69) / 12)
    for blk in range(8):
        n = round(f * 2 ** (20 - blk) / 49716)
        if n < 1024: return blk, n
    raise ValueError(m)

MOD = [0, 1, 2, 8, 9, 10, 16, 17, 18]            # opérateur modulateur de la voie (porteur : +3)

# instruments : (20, 40, 60, 80, E0) du modulateur, puis du porteur, puis C0 (rétroaction, liaison)
LEAD = ((0x21, 0x1A, 0xF2, 0x55, 0), (0x21, 0x00, 0xF4, 0x56, 0), 0x06)
PAD  = ((0x01, 0x24, 0x84, 0x13, 0), (0x01, 0x08, 0x82, 0x14, 0), 0x04)
BASS = ((0x01, 0x14, 0xF5, 0x37, 0), (0x01, 0x02, 0xF4, 0x38, 0), 0x08)
ECHO = ((0x21, 0x1A, 0xF2, 0x55, 0), (0x21, 0x0A, 0xF4, 0x56, 0), 0x06)

LEFT, RIGHT, BOTH = 0x10, 0x20, 0x30

def instrument(bank, ch, ins, pan):
    w = []
    for op, regs in ((MOD[ch], ins[0]), (MOD[ch] + 3, ins[1])):
        for base, v in zip((0x20, 0x40, 0x60, 0x80, 0xE0), regs):
            w.append((bank, base + op, v))
    w.append((bank, 0xC0 + ch, ins[2] | pan))
    return w

MELODY = [
    [72, 76, 79, 76, 74, 72, None, 67],
    [69, 72, 76, 72, 74, 76, None, None],
    [77, 76, 74, 72, 69, 72, 74, None],
    [71, 74, 79, 77, 76, 74, 72, 71],
    [79, None, 76, 79, 81, 79, 76, 72],
    [76, 74, 72, 74, 76, None, 69, 72],
    [74, 72, 69, 72, 77, 76, 74, 72],
    [71, None, 74, None, 79, None, None, None],
]
CHORDS = [(60, 64, 67), (57, 60, 64), (53, 57, 60), (55, 59, 62)] * 2
BASSN = [36, 45, 41, 43] * 2

events = {}
def at(t, *w): events.setdefault(t, []).extend(w)

def note(t, bank, ch, m, length):
    blk, n = fnum(m)
    at(t, (bank, 0xA0 + ch, n & 0xFF), (bank, 0xB0 + ch, 0x20 | blk << 2 | n >> 8))
    at(t + length, (bank, 0xB0 + ch, blk << 2 | n >> 8))

for b in range(8):
    t0 = b * BAR
    for i, m in enumerate(MELODY[b]):
        if m is None: continue
        note(t0 + i * EIGHTH, 0, 0, m, EIGHTH - 2)
        note((t0 + (i + 1) * EIGHTH) % (8 * BAR), 1, 0, m, EIGHTH - 3)   # écho, une croche plus tard
    for k, m in enumerate(CHORDS[b]):
        note(t0, 0, 1 + k, m, BAR - 3)
    for q in range(4):
        note(t0 + q * 2 * EIGHTH, 0, 4, BASSN[b], 2 * EIGHTH - 4)

init = [(1, 0x05, 0x01), (1, 0x04, 0x00), (0, 0x01, 0x20), (0, 0x08, 0x00), (0, 0xBD, 0x00)]
for ch in range(9):
    init += [(0, 0xB0 + ch, 0), (1, 0xB0 + ch, 0)]
init += instrument(0, 0, LEAD, BOTH)
for k in range(3): init += instrument(0, 1 + k, PAD, BOTH)
init += instrument(0, 4, BASS, BOTH)
init += instrument(1, 0, ECHO, RIGHT)

def writes(w):
    out = []
    for i in range(0, len(w), 127):
        part = w[i:i + 127]
        out.append(len(part))
        for bank, reg, val in part: out += [bank, reg, val]
    return out

def wait(k):
    out = []
    while k > 0:
        out.append(0x80 | min(k, 127)); k -= 127
    return out

data_init = writes(init)
loop = []
t = 0
total = 8 * BAR
for e in sorted(events):
    if e >= total: continue
    loop += wait(e - t) + writes(events[e]); t = e
loop += wait(total - t) + [0]

def db(label, b):
    s = [label + ':']
    for i in range(0, len(b), 16):
        s.append('        db ' + ','.join('#%02X' % x for x in b[i:i + 16]))
    return '\n'.join(s)

out = sys.argv[1] if len(sys.argv) > 1 else 'oplsong.inc'
open(out, 'w').write('; produit par mkoplsong.py - ne pas modifier\n' + db('oplsong', data_init) + '\n'
                     + db('oplsong_loop', loop) + '\n')
print('%s : init %d octets, boucle %d octets (%d trames)' % (out, len(data_init), len(loop), total))
