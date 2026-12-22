echo "--- ip"; ip -4 addr show wlan0 | grep inet; ip route | head -3
echo "--- dns/ping"; ping -c 3 -W 3 8.8.8.8 | tail -2; ping -c 2 -W 3 www.youtube.com | head -2
echo "--- wifi"; dumpsys wifi | grep -m3 -E "mWifiInfo|RSSI|Link speed"
echo "--- data"; date
echo "--- logcat smarttube (erros recentes)"; logcat -d -t 300 2>/dev/null | grep -i -E "smarttube|liskov|exoplayer" | grep -i -E "error|exception|fail" | tail -15
