# uso: raw_teste.sh <dev> <pkg> <ficheiro_bin>
d=$1; p=$2; f=$3
st() { sh /data/local/tmp/estado.sh $p | head -1 | cut -d' ' -f1-2; }
echo "abi64=[$(getprop ro.product.cpu.abilist64)] uname=$(uname -m)"
echo "inicio: $(st)"
a=$(date +%s%N); cat /data/local/tmp/$f > $d; r=$?; b=$(date +%s%N); echo "escrita rc=$r em $(( (b-a)/1000000 )) ms"
sleep 2; echo "depois: $(st)"
