#!/system/bin/sh
# Uso: fire.sh <alvo_ms_mod_1e9> <metodo> [dispositivo_input] [ficheiro_tecla]
# mksh = contas a 32 bits: trabalha-se com (segundos mod 10^6)*1000 + ms. Duas esperas com sleep fracionario.
t=$1; m=$2; dev=$3; k=$4
agora() { d=$(date +%s%N); echo $((10#${d:4:9})); }
dorme() { [ $1 -gt 0 ] && sleep $(( $1 / 1000 )).$(printf %03d $(( $1 % 1000 ))); }
i=$(agora)
dorme $(( t - i - 300 ))
s=$(agora)
dorme $(( t - s ))
case "$m" in
  cmd) cmd media_session dispatch play ;;
  raw) cat /data/local/tmp/$k > $dev ;;
  inp) input keyevent 126 ;;
esac
echo "disparado alvo=$t real=$(agora) inicio=$i aposSleep=$s" > /data/local/tmp/fire.out
