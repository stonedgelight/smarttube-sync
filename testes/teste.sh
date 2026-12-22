d=$(date +%s%N); echo "d=$d mod=$((10#${d:4:9}))"; t=$(( $((10#${d:4:9})) + 1500 )); a=$(date +%s%N); sh /data/local/tmp/fire.sh $t none; cat /data/local/tmp/fire.out
