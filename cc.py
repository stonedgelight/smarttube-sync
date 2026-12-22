# Controlo do Chromecast para o sincronismo.
# uso: python cc.py load <video_id> [lista] | playat <pc_ms> [cal_ms] | status | pause
import sys, time, json, os
import pychromecast
from pychromecast.controllers.youtube import YouTubeController
import uuid as _u

# --- CONFIGURACAO: chromecast.json, ao lado deste ficheiro (copiar de chromecast.exemplo.json) ---
#   host  endereco IP do Chromecast na rede local
#   uuid  identificador do Chromecast, lido em http://IP:8008/setup/eureka_info
#   nome  nome dado ao Chromecast
_cfg_f = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'chromecast.json')
if not os.path.exists(_cfg_f):
    sys.exit('Falta o chromecast.json. Copia o chromecast.exemplo.json para chromecast.json e ajusta-o.')
with open(_cfg_f, encoding='utf-8-sig') as _f:
    _cfg = json.load(_f)
HOST = _cfg['host']
UUID = _u.UUID(_cfg['uuid'])
NOME = _cfg.get('nome', 'Chromecast')
# --- fim da configuracao ---

def ligar():
    # ligacao direta pelo IP, sem descoberta mDNS (uuid lido em http://IP:8008/setup/eureka_info)
    c = pychromecast.get_chromecast_from_host((HOST, 8009, UUID, 'Chromecast', NOME), tries=3, timeout=10)
    c.wait(timeout=15)
    return c

def estado(mc):
    s = mc.status
    return {'estado': s.player_state, 'pos_ms': int((s.adjusted_current_time or 0) * 1000), 'pc_ms': int(time.time() * 1000)}

def esperar(mc, alvo, seg):
    t = time.time() + seg
    while time.time() < t:
        if mc.status.player_state in alvo: return True
        time.sleep(0.1)
    return False

cmd = sys.argv[1]
c = ligar(); mc = c.media_controller
if cmd == 'load':
    mc.block_until_active(timeout=10) if mc.status.player_state not in ('UNKNOWN', None) else None
    try:
        if mc.status.player_state in ('PLAYING', 'BUFFERING'): mc.pause(); time.sleep(1)
    except Exception: pass
    yt = YouTubeController(); c.register_handler(yt)
    t0 = time.time()
    yt.play_video(sys.argv[2], sys.argv[3] if len(sys.argv) > 3 else None)
    time.sleep(2)
    mc.block_until_active(timeout=30)
    ok = False; lim = time.time() + 60
    while time.time() < lim:
        mc.update_status(); time.sleep(0.4)
        s = mc.status
        if s.player_state == 'PLAYING' and s.content_id == sys.argv[2]: ok = True; break
    time.sleep(0.8)
    for i in range(20):
        mc.pause(); time.sleep(0.8); mc.update_status(); time.sleep(0.4)
        if mc.status.player_state == 'PAUSED' and (mc.status.current_time or 0) > 0: break
    if (mc.status.current_time or 0) > 5:
        mc.seek(1.0); time.sleep(1.5)
        for i in range(4):
            mc.update_status(); time.sleep(0.4)
            if mc.status.player_state == 'PAUSED': break
            mc.pause(); time.sleep(0.8)
    time.sleep(0.8); mc.update_status(); time.sleep(0.5)
    print(json.dumps({'tocou': ok, 'conteudo': mc.status.content_id, **estado(mc), 'pos_pausa_ms': int((mc.status.current_time or 0) * 1000)}))
elif cmd == 'playat':
    mc.block_until_active(timeout=10)
    alvo = float(sys.argv[2]) / 1000.0 - float(sys.argv[3] if len(sys.argv) > 3 else 0) / 1000.0
    while time.time() < alvo - 0.05: time.sleep(0.01)
    while time.time() < alvo: pass
    real = time.time(); mc.play()
    print(json.dumps({'alvo_ms': int(alvo * 1000), 'enviado_ms': int(real * 1000)}))
elif cmd == 'status':
    # 7 amostras; para cada uma, posicao - hora do PC; devolve a mediana (posicao no instante PC = 0)
    mc.block_until_active(timeout=10); am = []
    for i in range(7):
        mc.update_status(); time.sleep(0.35)
        s = mc.status
        if s.current_time is not None and s.last_updated is not None:
            am.append(s.current_time * 1000 - s.last_updated.timestamp() * 1000)
    am.sort()
    print(json.dumps({'estado': mc.status.player_state, 'atraso_mediano_ms': int(am[len(am)//2]) if am else 0, 'n': len(am), 'disp_ms': int(am[-1]-am[0]) if am else 0}))
elif cmd == 'pause':
    mc.block_until_active(timeout=10); mc.pause(); print('{}')
