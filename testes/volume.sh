# Uso: volume.sh get | set <percentagem>   (stream de musica = 3)
c="cmd media_session"; $c volume --stream 3 --get >/dev/null 2>&1 || c="media"
out=$($c volume --stream 3 --get 2>&1)
cur=$(echo "$out" | grep -o 'volume is [0-9]*' | grep -o '[0-9]*$'); max=$(echo "$out" | grep -o 'in range \[[0-9]*\.\.[0-9]*\]' | grep -o '[0-9]*\]' | tr -d ']')
if [ "$1" = set ]; then n=$(( max * $2 / 100 )); [ $n -lt 1 ] && n=1; $c volume --stream 3 --set $n >/dev/null 2>&1; out=$($c volume --stream 3 --get 2>&1); cur=$(echo "$out" | grep -o 'volume is [0-9]*' | grep -o '[0-9]*$'); fi
echo "volume=$cur max=$max via=$c"
