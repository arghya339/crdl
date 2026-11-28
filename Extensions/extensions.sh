#!/bin/bash

isAndroid=false; isMacOS=false; isLinux=false
if [ -d "/sdcard" ] && [ -d "/system" ]; then
  isAndroid=true
elif [ "$(uname)" == "Darwin" ]; then
  isMacOS=true
else
  isLinux=true
fi

[ $isAndroid == true ] && filename="android.md" || filename="desktop.md"
mdFile=$(curl -sL "https://raw.githubusercontent.com/arghya339/crdl/refs/heads/main/Extensions/${filename}")

mapfile -t lines <<< "$mdFile"
urls=()
for line in "${lines[@]}"; do
  ( [ -z "$line" ] || grep -qE '(MV2|~~)' <<< "$line" ) && continue
  urls+=("$line")
done

[ $isAndroid == true ] && { am start -n org.chromium.chrome/org.chromium.chrome.browser.ChromeTabbedActivity &>/dev/null && sleep 15; }
for ((i=0; i<${#urls[@]}; i++)); do
  url=$(awk -F'[()]' '{print $2}' <<< "${urls[i]}")
  if [ $isAndroid == true ]; then
    am start -n org.chromium.chrome/org.chromium.chrome.browser.ChromeTabbedActivity -a android.intent.action.VIEW -d "$url" &>/dev/null && sleep 0.5
  elif [ $isMacOS == true ]; then
    [ $i -eq 0 ] && open -na "/Applications/Chromium.app" --args --new-window "$url" || open -a "/Applications/Chromium.app" "$url"
  else
    [ $i -eq 0 ] && /usr/local/bin/chromium --new-window "$url" &>/dev/null & || /usr/local/bin/chromium "$url" &>/dev/null &
  fi
done
