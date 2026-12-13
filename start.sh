#!/bin/bash
PY="$WINEPREFIX/drive_c/Python/python.exe"
MT5="$WINEPREFIX/drive_c/Program Files/MetaTrader 5/terminal64.exe"

if [ ${#VNC_PASSWORD} -lt 8 ]; then
  echo "Set VNC_PASSWORD (8 characters) in the Environment tab"; exit 1
fi
mkdir -p /root/.vnc "$WINEPREFIX/logs"
printf '%s\n' "$VNC_PASSWORD" | tigervncpasswd -f > /root/.vnc/passwd
chmod 600 /root/.vnc/passwd
rm -f /tmp/.X1-lock /tmp/.X11-unix/X1
Xtigervnc :1 -geometry "${VNC_GEOMETRY:-1366x768}" -depth 24 -rfbport 5901 \
  -localhost=0 -SecurityTypes VncAuth -PasswordFile /root/.vnc/passwd &
XPID=$!
sleep 3

if [ ! -f "$WINEPREFIX/system.reg" ]; then
  echo "[setup] creating Wine folder"
  WINEDLLOVERRIDES="mscoree,mshtml=" wineboot -u; wineserver -w
fi
winecfg -v win10; wineserver -w

if [ ! -f "$PY" ]; then
  echo "[setup] installing Windows Python"
  wget -qO /tmp/python.exe https://www.python.org/ftp/python/3.11.9/python-3.11.9-amd64.exe &&
    wine /tmp/python.exe /quiet InstallAllUsers=1 TargetDir='C:\Python' Include_test=0
  wineserver -w
  [ -f "$PY" ] || echo "[ERROR] Windows Python did not install"
fi

if [ ! -f "$MT5" ]; then
  echo "[setup] installing MT5 (watch over VNC if it waits for a click)"
  if wget -qO /tmp/mt5setup.exe https://download.mql5.com/cdn/web/metaquotes.software.corp/mt5/mt5setup.exe; then
    wine /tmp/mt5setup.exe /auto &
    # the installer opens the terminal when it has finished
    for i in $(seq 120); do pgrep -f 'terminal64\.exe' >/dev/null && break; sleep 5; done
    sleep 15; wineserver -k
  fi
  [ -f "$MT5" ] || echo "[ERROR] MT5 did not install"
fi

if [ -d "$WINEPREFIX/app" ]; then
  cd "$WINEPREFIX/app" || exit 1
  # fix Windows line endings in copied scripts
  sed -i 's/\r$//' ./*.sh ./*.desktop 2>/dev/null
  if [ -f requirements.txt ] && [ -f "$PY" ]; then
    want=$(md5sum < requirements.txt)
    if [ "$want" != "$(cat "$WINEPREFIX/.requirements" 2>/dev/null)" ]; then
      echo "[setup] installing Python packages"
      # numpy 2 crashes under Wine / is not supported by MetaTrader5 here
      wine "$PY" -m pip install -r requirements.txt "numpy<2" &&
        echo "$want" > "$WINEPREFIX/.requirements"
      wineserver -w
    fi
  fi
  [ -f services.sh ] && source ./services.sh
else
  echo "[waiting] copy app/ into $WINEPREFIX/app, add .env, then restart the service"
fi

echo "[ready] VNC on 5901"
wait $XPID
