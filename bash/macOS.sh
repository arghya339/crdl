#!/bin/bash

# Copyright (C) 2025, Arghyadeep Mondal <github.com/arghya339>

CreateAppIcon() {
  source="$crdl/ChromiumSetup.png"
  [ ! -f "$source" ] && curl -L --progress-bar -C - -o "$source" "https://raw.githubusercontent.com/arghya339/crdl/refs/heads/main/.Icon/ChromiumSetup.png"
  PointSizeNames=("16x16" "16x16@2x" "32x32" "32x32@2x" "128x128" "128x128@2x" "256x256" "256x256@2x" "512x512" "512x512@2x")
  PixelResolutions=("16" "32" "32" "64" "128" "256" "256" "512" "512" "1024")
  iconset="$crdl/ChromiumSetup.iconset"
  mkdir -p $iconset
  for ((i=0; i<${#PointSizeNames[@]}; i++)); do
    [ ${PixelResolutions[i]} -eq 1024 ] && cp $source $iconset/icon_${PointSizeNames[i]}.png || sips -z ${PixelResolutions[i]} ${PixelResolutions[i]} $source --out $iconset/icon_${PointSizeNames[i]}.png
  done
  iconutil -c icns $iconset -o $crdl/ChromiumSetup.icns && rm -rf $iconset
}
CreateScriptLaunchpadShortcuts() {
  shortcutLabel=${1}
  scriptPath=${2}
  Interactive=${3:-true}
  [ ! -f "$crdl/ChromiumSetup.icns" ] && CreateAppIcon
  mkdir -p "/Applications/${shortcutLabel}.app/Contents/Resources"
  cp "$crdl/ChromiumSetup.icns" "/Applications/${shortcutLabel}.app/Contents/Resources/ChromiumSetup.icns"
  mkdir -p "/Applications/${shortcutLabel}.app/Contents/MacOS"
  [ $Interactive == true ] && echo -e "#!/bin/bash\nosascript -e 'tell application \"Terminal\" to do script \"bash ${scriptPath}\"'\nosascript -e 'tell application \"System Events\" to set frontmost of process \"Terminal\" to true'" > "/Applications/${shortcutLabel}.app/Contents/MacOS/launcher" || echo -e "#!/bin/bash\nexport PATH="/usr/local/bin:/opt/homebrew/bin:/usr/bin:/bin:/usr/sbin:/sbin"\nsource ${scriptPath}" > "/Applications/${shortcutLabel}.app/Contents/MacOS/launcher"
  chmod +x "/Applications/${shortcutLabel}.app/Contents/MacOS/launcher"
  cat > "/Applications/${shortcutLabel}.app/Contents/Info.plist" <<EOL
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleExecutable</key>
    <string>launcher</string>
    <key>CFBundleIconFile</key>
    <string>ChromiumSetup</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
</dict>
</plist>
EOL
  touch /Applications/${shortcutLabel}.app
  killall Dock
}
[ ! -d "/Applications/crdl.app/" ] && CreateScriptLaunchpadShortcuts "crdl" "$HOME/.crdl.sh"
[ ! -d "/Applications/crup.app/" ] && CreateScriptLaunchpadShortcuts "crup" "$crdl/crup.sh" "false"

# Chromium required macOS 12 (Monterey) or later
productVersion=$(sw_vers -productVersion | cut -d '.' -f1)
[ $productVersion -lt 12 ] && { echo -e "$bad ${Red}macOS $productVersion is not supported by Chromium !!${Reset}"; open "https://www.firefox.com/"; exit 1; }  # Chromium: macOS 12+ || FireFox: macOS 10.15+
crZIP="chrome-mac"
[ $(uname -m) == "x86_64" ] && { snapshotPlatform="Mac"; Arch=amd64; } || { snapshotPlatform="Mac_Arm"; Arch=arm64; }
platform=Mac
[ -f "$crdlJson" ] && AutoUpdatesDependencies=$(jq -r '.AutoUpdatesDependencies' "$crdlJson" 2>/dev/null) || AutoUpdatesDependencies=true

case "$(sw_vers --productVersion)" in
  27.*) codename="GoldenGate" ;;
  26.*) codename="Tahoe" ;;
  15.*) codename="Sequoia" ;;
  14.*) codename="Sonoma" ;;
  13.*) codename="Ventura" ;;
  12.*) codename="Monterey" ;;
  11.*) codename="BigSur" ;;
  10.15*) codename="Catalina" ;;
  10.14*) codename="Mojave" ;;
  10.13*) codename="HighSierra" ;;
  10.12*) codename="Sierra" ;;
  10.11*) codename="ElCapitan" ;;
  10.10*) codename="Yosemite" ;;
  10.9*) codename="Mavericks" ;;
  10.8*) codename="MountainLion" ;;
  10.7*) codename="Lion" ;;
  10.6*) codename="SnowLeopard" ;;
esac

installPkg() {
  fileName=$(basename $dlUrl)

  echo -e "$running Downloading $fileName from $dlUrl.."
  while true; do
    curl -L --progress-bar -C - -o $HOME/Downloads/$fileName $dlUrl && break || sleep 5
  done

  echo -e "$running Installing $fileName package.."
  sudo installer -pkg ~/Downloads/$fileName -target "/Volumes/Macintosh HD" -allowUntrusted &>/dev/null && { echo "success"; rm -f ~/Downloads/$fileName; } || echo "failure"
}

installPort() {
  ghRespJson=$(curl -sL https://api.github.com/repos/macports/macports-base/releases/latest)
  if jq --version &>/dev/null; then
    dlUrl=$(jq -r --arg ew "-$codename.pkg" '.assets[] | select(.name | endswith($ew)) | .browser_download_url' <<< "$ghRespJson")
  else
    dlUrl=$(grep -o '"browser_download_url": *"[^"]*"' <<< "$ghRespJson" | sed 's/.*"\(https[^"]*\)"/\1/' | grep -- "-${codename}.pkg$")
  fi
  installPkg
}

installBrew() {
  if [ $(uname -m) == "x86_64" ]; then
    dlUrl="https://github.com/Homebrew/brew/releases/download/6.0.22/Homebrew.pkg"; installPkg
  else
    /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
  fi
}

portUpdate() {
  if grep -q "^$1" <<< "$outdatedPorts"; then
    echo -e "$running Upgrading $1 ports"
    sudo port -N upgrade $1 &>/dev/null
  fi
}

portInstall() {
  if grep -q "$1" <<< "$installedPorts"; then
    portUpdate "$1"
  else
    echo -e "$running Installing $1 ports.."
    sudo port -N install $1 &>/dev/null
  fi
}

portUninstall() {
  installedPorts=$(port installed)
  if grep -q "$1" <<< "$installedPorts"; then
    echo -e "$running Uninstalling $1 ports.."
    sudo port -N uninstall $1
  fi
}

brewUpdate() {
  formulae=$1
  if echo "$outdatedFormulae" | grep -q "^$formulae" 2>/dev/null; then
    echo -e "$running Upgrading $formulae formulae.."
    brew upgrade "$formulae" > /dev/null 2>&1
  fi
}

brewInstall() {
  formulae=$1
  if echo "$formulaeList" | grep -q "$formulae" 2>/dev/null; then
    brewUpdate "$formulae"
  else
    echo -e "$running Installing $formulae formulae.."
    brew install "$formulae" > /dev/null 2>&1
  fi
}

brewUninstall() {
  formulaeList=$(brew list 2>/dev/null)
  formulae=$1
  if echo "$formulaeList" | grep -q "$formulae" 2>/dev/null; then
    echo -e "$running Uninstalling $formulae formulae.."
    brew uninstall "$formulae" > /dev/null 2>&1
  fi
}

pkgUninstall() { grep -qE '^ca-certificates$' <<< "$1" && brewUninstall "$1" || portUninstall "$1"; }

dependencies() {
  port version &>/dev/null && sudo port selfupdate &>/dev/null || installPort
  installedPorts=$(port installed 2>/dev/null); outdatedPorts=$(port outdated 2>/dev/null)
  brew --version &>/dev/null && brew update &>/dev/null || installBrew
  formulaeList=$(brew list 2>/dev/null); outdatedFormulae=$(brew outdated 2>/dev/null)

  portInstall "bash"  # bash update
  portInstall "grep"  # grep update
  portInstall "curl"  # curl update
  portInstall "aria2"  # aria2 install/update
  brewInstall "ca-certificates"  # ca-certificates update
  portInstall "jq"  # jq install/update
  [ $(uname -m) == "x86_64" ] && portInstall "pv" || pkgInstall "pv"  # brew porvide newer version of pv than port
  portInstall "pup"  # pup install/update
  
  # https://github.com/aria2/aria2/issues/1920
  aria2Executing=$(aria2c -q -d "$HOME" -o aria2Executing --ca-certificate="/etc/ssl/cert.pem" --async-dns=true --async-dns-server="$googleIP" "https://one.one.one.one/")
  if echo "$aria2Executing" | grep -q "--async-dns=true" 2>/dev/null; then
    curl -L --progress-bar -C - -o $Download/aria2c-macos-$Arch.tar https://github.com/tofuliang/aria2/releases/download/20240919/aria2c-macos-$Arch.tar
    pv "$Download/aria2c-macos-$Arch.tar" | tar -xf - -C "$Download" && rm -f "$Download/aria2c-macos-$Arch.tar"
    sudo mv $Download/aria2c /usr/local/bin/aria2c
    aria2c -v &>/dev/null && aria2c -v | head -1 | awk '{print $3}' || { sudo xattr -d com.apple.quarantine /usr/local/bin/aria2c && aria2c -v | head -1; }
    rm -f ~/aria2Executing
  else
    rm -f ~/aria2Executing
  fi
}
[ "$AutoUpdatesDependencies" == true ] && { checkInternet && dependencies; }

appInstall() {
  local filePath=${1}
  [ -d "/Applications/Chromium.app" ] && osascript -e 'quit app "Chromium"'
  cp -R $filePath /Applications/ 2>/dev/null && { installStatus=0; open -a "Chromium"; } || installStatus=1
}

# https://developer.apple.com/library/archive/documentation/MacOSX/Conceptual/BPSystemStartup/Chapters/CreatingLaunchdJobs.html
LaunchAgents() {
  mkdir -p $HOME/Library/LaunchAgents/
  cat > "$HOME/Library/LaunchAgents/com.${USER}.crup.plist" <<EOL
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>Label</key>
    <string>com.${USER}.crup</string>

    <key>ProgramArguments</key>
    <array>
        <string>/Users/${USER}/.crdl/crup.sh</string>
    </array>

    <key>KeepAlive</key>
    <dict>
        <key>NetworkState</key>
        <true/>
    </dict>

    <key>RunAtLoad</key>
    <${Boot}/>
EOL
  if [ "$Scheduler" != "None" ]; then
    if [ -z "$SchedulerS" ]; then
      case "$Scheduler" in
        15min) SchedulerS=$((60 * 15)) ;;
        30min) SchedulerS=$((60 * 30)) ;;
        1h) SchedulerS=$((60 * 60)) ;;
        3h) SchedulerS=$((60 * 60 * 3)) ;;
        6h) SchedulerS=$((60 * 60 * 6)) ;;
        9h) SchedulerS=$((60 * 60 * 9)) ;;
        12h) SchedulerS=$((60 * 60 * 12)) ;;
      esac
    fi
    cat >> "$HOME/Library/LaunchAgents/com.${USER}.crup.plist" <<EOL

    <key>StartInterval</key>
    <integer>${SchedulerS}</integer>
EOL
  fi
  if [ "$Timer" != "None" ]; then
    HH="${Timer%:*}"
    MM="${Timer#*:}"
    cat >> "$HOME/Library/LaunchAgents/com.${USER}.crup.plist" <<EOL

    <key>StartCalendarInterval</key>
    <dict>
        <key>Minute</key>
        <integer>${MM}</integer>
        <key>Hour</key>
        <integer>${HH}</integer>
    </dict>
EOL
  fi
  cat >> "$HOME/Library/LaunchAgents/com.${USER}.crup.plist" <<EOL

    <key>StandardOutPath</key>
    <string>/tmp/crup.stdout</string>
    <key>StandardErrorPath</key>
    <string>/tmp/crup.stderr</string>
</dict>
</plist>
EOL
  launchctl unload $HOME/Library/LaunchAgents/com.${USER}.crup.plist
  launchctl load $HOME/Library/LaunchAgents/com.${USER}.crup.plist
  launchctl list | grep crup
}
