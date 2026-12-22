for p in "$@"; do
  case $p in
    tap:*) xy=${p#tap:}; input tap ${xy%,*} ${xy#*,} ;;
    key:*) input keyevent ${p#key:} ;;
    sleep:*) sleep ${p#sleep:} ;;
    url:*) am start -a android.intent.action.VIEW -d "https://www.youtube.com/watch?v=${p#url:}" -p $(pm list packages | grep -o 'org.smarttube.[a-z]*' | head -1) >/dev/null ;;
  esac
done
uiautomator dump /sdcard/ui.xml >/dev/null 2>&1; screencap -p /sdcard/ui.png
