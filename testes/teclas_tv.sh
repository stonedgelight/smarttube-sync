# Nota: os dispositivos de entrada (event0, event2, event4) e o pacote sao os da TV do autor. Ver os do teu aparelho com 'getevent -pl' (info.sh).
st() { sh /data/local/tmp/estado.sh org.smarttube.stable | head -1 | cut -d' ' -f1-2; }
ev() { sendevent $1 1 $2 1; sendevent $1 0 0 0; sendevent $1 1 $2 0; sendevent $1 0 0 0; }
echo "inicio: $(st)"
input keyevent 126; sleep 3; echo "input 126 MEDIA_PLAY: $(st)"
input keyevent 127; sleep 3; echo "input 127 MEDIA_PAUSE: $(st)"
media dispatch play; sleep 3; echo "media dispatch play: $(st)"
media dispatch pause; sleep 3; echo "media dispatch pause: $(st)"
ev /dev/input/event4 207; sleep 3; echo "event4 KEY_PLAY: $(st)"
ev /dev/input/event4 201; sleep 3; echo "event4 KEY_PAUSECD: $(st)"
ev /dev/input/event2 164; sleep 3; echo "event2 KEY_PLAYPAUSE: $(st)"
ev /dev/input/event2 164; sleep 3; echo "event2 KEY_PLAYPAUSE: $(st)"
ev /dev/input/event0 207; sleep 3; echo "event0 KEY_PLAY: $(st)"
ev /dev/input/event0 201; sleep 3; echo "event0 KEY_PAUSECD: $(st)"
