# Gera um ficheiro de tecla pre-gravada: quatro estruturas input_event de 32 bits (16 bytes cada).
# uso: python gerar_tecla.py <codigo_da_tecla> [ficheiro_de_saida]
# Exemplo: python gerar_tecla.py 207   ->   key207_32.bin (KEY_PLAY)
# Codigos do Linux (linux/input-event-codes.h): 164 KEY_PLAYPAUSE, 201 KEY_PAUSECD, 207 KEY_PLAY.
import struct, sys
cod = int(sys.argv[1])
saida = sys.argv[2] if len(sys.argv) > 2 else 'key%d_32.bin' % cod
# input_event de 32 bits: segundos (4 bytes), microssegundos (4), tipo (2), codigo (2), valor (4). Tempo a zero.
def ev(tipo, codigo, valor): return struct.pack('<IIHHi', 0, 0, tipo, codigo, valor)
# tecla premida, sincronizacao, tecla largada, sincronizacao
dados = ev(1, cod, 1) + ev(0, 0, 0) + ev(1, cod, 0) + ev(0, 0, 0)
with open(saida, 'wb') as f: f.write(dados)
print(saida, len(dados), 'bytes')
