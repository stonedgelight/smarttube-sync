p=$1
st() { sh /data/local/tmp/estado.sh $p | head -1 | cut -d' ' -f1-2; }
echo "antes: $(st)"
am start -a android.intent.action.VIEW -d 'https://www.youtube.com/watch?v=dQw4w9WgXcQ&t=100' -p $p >/dev/null; sleep 9; echo "t=100: $(st)"
am start -a android.intent.action.VIEW -d 'https://www.youtube.com/watch?v=dQw4w9WgXcQ&t=0' -p $p >/dev/null; sleep 9; echo "t=0: $(st)"
am start -a android.intent.action.VIEW -d 'https://www.youtube.com/watch?v=dQw4w9WgXcQ&t=1' -p $p >/dev/null; sleep 9; echo "t=1: $(st)"
