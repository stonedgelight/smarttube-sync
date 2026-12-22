p=org.smarttube.stable
logcat -c; logcat -G 4M 2>/dev/null
am force-stop $p; sleep 1
input keyevent 224
date '+pedido %H:%M:%S'
am start -W -a android.intent.action.VIEW -d 'https://www.youtube.com/watch?v=aqz-KE-bpKQ&t=1' -p $p | grep -E "TotalTime|Status"
for s in 3 6 10 15 25 40; do sleep $(( s - ${prev:-0} )); prev=$s; echo "T+$s $(sh /data/local/tmp/estado.sh $p | head -1)"; done
pid=$(pidof $p); echo "pid=$pid"
logcat -d --pid=$pid > /data/local/tmp/proj_logcat.txt 2>/dev/null || logcat -d > /data/local/tmp/proj_logcat.txt
cmd media_session dispatch pause
