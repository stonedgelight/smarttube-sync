# Nota: o dispositivo de entrada (event0, recetor "ff200000.pwm") e o pacote sao os do projetor do autor. Ver os do teu aparelho com 'getevent -pl' (info.sh).
st() { sh /data/local/tmp/estado.sh org.smarttube.stable | head -1 | cut -d' ' -f1-2; }
ev() { sendevent /dev/input/event0 1 $1 1; sendevent /dev/input/event0 0 0 0; sendevent /dev/input/event0 1 $1 0; sendevent /dev/input/event0 0 0 0; }
echo "inicio: $(st)"
ev 164; sleep 2; echo "event0 KEY_PLAYPAUSE: $(st)"
ev 164; sleep 2; echo "event0 KEY_PLAYPAUSE: $(st)"
input keyevent 127; sleep 2; echo "input 127: $(st)"
input keyevent 126; sleep 2; echo "input 126: $(st)"
cmd media_session dispatch pause 2>&1 | tail -1; sleep 2; echo "cmd pause: $(st)"
a=$(date +%s%N); sendevent /dev/input/event0 1 164 1; sendevent /dev/input/event0 0 0 0; sendevent /dev/input/event0 1 164 0; sendevent /dev/input/event0 0 0 0; b=$(date +%s%N); echo "t_sendevent_ms=$(( (b-a)/1000000 ))"
sleep 2; echo "fim: $(st)"
ls /dev/input/; getevent -pl 2>/dev/null | grep -B1 -A2 "ff200000" | head -5
