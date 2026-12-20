"""Table des sommes des blocs de 256 octets des pages CARTTEST (test 9, lecture aleatoire) :
cartsum8.inc / cartsum16.inc / cartsum32.inc, incluses dans la page 0 (qui reste dans la RAM de la PicoCPC).
Meme generateur que carttest.asm (LFSR, graine #5A3C xor p*#101, #3B00 octets en #C100)."""
for NP in (8, 16, 32):
    with open(f'cartsum{NP}.inc', 'w') as o:
        o.write(f'; produit par mkcartsum.py : somme 16 bits de chaque bloc de 256 octets, pages 1-{NP - 1}, blocs #C100-#FB00\n')
        for p in range(1, NP):
            seed = 0x5A3C ^ (p * 0x101); d = []
            for _ in range(0x3B00):
                seed = (seed >> 1) ^ 0xB400 if seed & 1 else seed >> 1
                d.append(seed & 0xFF)
            sums = [sum(d[k * 256:(k + 1) * 256]) & 0xFFFF for k in range(0x3B)]
            o.write('        dw ' + ','.join('#%04X' % s for s in sums) + '\n')
