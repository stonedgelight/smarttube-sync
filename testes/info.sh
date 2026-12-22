echo "--- which:"; ls -l /system/bin/media /system/bin/sendevent /system/bin/getevent 2>&1
echo "--- teclas multimedia por dispositivo de entrada:"
getevent -pl 2>/dev/null | grep -E "^add device|name:|KEY_PLAYPAUSE|KEY_PLAY |KEY_PLAYCD|KEY_PAUSE|KEY_PAUSECD|KEY_MEDIA" 
echo "--- media dispatch:"; media 2>&1 | head -5
echo "--- uptime/elapsed:"; cat /proc/uptime
echo "--- sessoes:"; dumpsys media_session | grep -E "package=|state=PlaybackState" | head -8
