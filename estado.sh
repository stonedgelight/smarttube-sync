#!/system/bin/sh
# Estado da sessao de media mais recente do pacote (pode haver mais de uma).
p=$1
up=$(cut -d' ' -f1 /proc/uptime); ns=$(date +%s%N)
dumpsys media_session | awk -v p="package=$p" '/package=/{f=index($0,p)} f && /state=PlaybackState/ {print}' | grep -o "state=[0-9]*, position=[0-9-]*, buffered position=[0-9-]*, speed=[0-9.]*, updated=[0-9]*" | sed 's/, / /g; s/buffered position/buffered/' | awk '{split($5,u,"="); if (u[2]+0>=m) {m=u[2]+0; l=$0}} END{print l}'
echo "uptime=$up ns=$ns"
