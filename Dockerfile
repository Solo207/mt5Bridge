FROM debian:bookworm-slim
# Pinned on purpose: Wine 11.0 stable is refused by MT5. Do not change to "latest".
ARG WINE_VERSION=11.10~bookworm-1
ENV DEBIAN_FRONTEND=noninteractive LANG=C.UTF-8 WINEPREFIX=/root/.mt5 WINEDEBUG=-all DISPLAY=:1

RUN dpkg --add-architecture i386 \
 && apt-get update && apt-get install -y --no-install-recommends ca-certificates wget curl \
 && mkdir -p /etc/apt/keyrings \
 && wget -qO /etc/apt/keyrings/winehq-archive.key https://dl.winehq.org/wine-builds/winehq.key \
 && wget -qP /etc/apt/sources.list.d/ https://dl.winehq.org/wine-builds/debian/dists/bookworm/winehq-bookworm.sources \
 && printf 'Package: *wine*\nPin: version %s\nPin-Priority: 1001\n' "$WINE_VERSION" > /etc/apt/preferences.d/wine \
 && apt-get update && apt-get install -y --install-recommends winehq-staging \
 && wine --version | grep -q "${WINE_VERSION%%~*}"

RUN apt-get install -y --no-install-recommends \
      tigervnc-standalone-server tigervnc-tools lxqt-core openbox qterminal featherpad \
      breeze-icon-theme dbus-x11 zenity python3 procps tini fonts-liberation \
 && rm -rf /var/lib/apt/lists/* \
 && mkdir -p /root/.config/lxqt \
 && printf '[General]\nwindow_manager=openbox\n' > /root/.config/lxqt/session.conf

COPY start.sh /start.sh
RUN sed -i 's/\r$//' /start.sh
EXPOSE 8000 5901
ENTRYPOINT ["tini", "--", "bash", "/start.sh"]
