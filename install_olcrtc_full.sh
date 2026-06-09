#!/bin/sh
# ═══════════════════════════════════════════════════════════
# OlcRTC-OpenWRT — Полная установка с поддержкой Jitsi + Tunnel
# Архитектура: aarch64 (RouteRich / OpenWRT ARM64)
# ═══════════════════════════════════════════════════════════

echo ""
echo "=== OlcRTC-OpenWRT + Jitsi + Tunnel ==="
echo ""

# ── 1. Установка оригинальной панели ─────────────────────
echo ">>> Шаг 1: Установка панели OlcRTC..."
wget -qO /tmp/install_base.sh https://raw.githubusercontent.com/tankionline2005/OlcRTC-OpenWRT/main/install.sh
printf "1\n" | sh /tmp/install_base.sh
rm -f /tmp/install_base.sh
echo ">>> Панель установлена."

# ── 2. Замена бинарника ───────────────────────────────────
echo ">>> Шаг 2: Загрузка нового бинарника..."
wget -qO /tmp/olcrtc-new "https://github.com/margin400-pixel/olcrtc.bin/releases/download/olcrtcARMv8/olcrtc.bin"
SIZE=$(wc -c < /tmp/olcrtc-new 2>/dev/null || echo 0)
if [ "$SIZE" -lt 1000000 ]; then
    echo "ОШИБКА: Бинарник не скачался"
    exit 1
fi
/etc/init.d/olcrtc stop 2>/dev/null
sleep 1
cp /tmp/olcrtc-new /usr/bin/olcrtc
chmod +x /usr/bin/olcrtc
rm -f /tmp/olcrtc-new
olcrtc 2>&1 | grep -q "config.yaml" && echo ">>> Новый бинарник установлен." || { echo "ОШИБКА: Бинарник не работает!"; exit 1; }

# ── 3. Jitsi патч для UI ─────────────────────────────────
echo ">>> Шаг 3: Jitsi патч..."
F="/www/luci-static/resources/view/olcrtc/main.js"
T="${F}.tmp"
if [ -f "$F" ] && ! grep -q "'jitsi'" "$F"; then
    cp "$F" "${F}.bak"
    awk "/var COMPAT = \{/ { print; print \"    jitsi    : ['datachannel', 'vp8channel', 'seichannel', 'videochannel'],\"; next } { print }" "$F" > "$T" && mv "$T" "$F"
    sed -i "s#var knownCarriers   = \['telemost', 'jazz', 'wbstream'\]#var knownCarriers   = ['jitsi', 'telemost', 'jazz', 'wbstream']#" "$F"
    sed -i "s#var carriers   = \['telemost', 'jazz', 'wbstream'\]#var carriers   = ['jitsi', 'telemost', 'jazz', 'wbstream']#" "$F"
    sed -i "s#COMPAT\[carrier\] || COMPAT\['telemost'\]#COMPAT[carrier] || COMPAT['jitsi']#" "$F"
    sed -i "s#var names = { telemost: 'Telemost'#var names = { jitsi: 'Jitsi', telemost: 'Telemost'#" "$F"
    sed -i "s#COMPAT\[cfg\.carrier\] || COMPAT\['telemost'\]#COMPAT[cfg.carrier] || COMPAT['jitsi']#" "$F"
    sed -i "s#|| 'telemost',#|| 'jitsi',#" "$F"
    sed -i 's#Telemost и Jazz — запрещён#Jitsi — OK, Telemost и Jazz — нет#' "$F"
    awk "/E\('option', \{ value: 'telemost', selected: cfg\.carrier === 'telemost'/ { print \"            E('option', { value: 'jitsi',    selected: cfg.carrier === 'jitsi'    ? '' : null }, 'Jitsi (meet.jit.si)'),\" } { print }" "$F" > "$T" && mv "$T" "$F"
    grep -q "'jitsi'" "$F" && echo ">>> Jitsi патч применён!" || { echo ">>> Патч не применился"; cp "${F}.bak" "$F"; }
else
    echo ">>> Jitsi уже есть или файл не найден."
fi

# ── 4. Кнопка туннеля в UI ───────────────────────────────
echo ">>> Шаг 4: Кнопка туннеля..."
if [ -f "$F" ] && ! grep -q "tunnelStatus" "$F"; then
    awk '
/\[startBtn, stopBtn\]/ {
    print "            E('"'"'div'"'"', { style: '"'"'display:flex;align-items:center;gap:8px;flex-wrap:wrap;margin-top:12px;'"'"' }, ["
    print "                startBtn, stopBtn,"
    print "                E('"'"'span'"'"', { id: '"'"'tunnelStatus'"'"', style: '"'"'font-size:0.95em;color:#8b949e;'"'"' }, '"'"'⚫ Туннель ВЫКЛ'"'"'),"
    print "                E('"'"'button'"'"', {"
    print "                    class: '"'"'btn cbi-button'"'"',"
    print "                    style: '"'"'background:#1a3a5c;color:#7ec8e3;border:1px solid #2a5a8c;'"'"',"
    print "                    click: ui.createHandlerFn(self, function() {"
    print "                        var st = document.getElementById('"'"'tunnelStatus'"'"');"
    print "                        var on = st.textContent.indexOf('"'"'ВЫКЛ'"'"') !== -1;"
    print "                        return callExec(on ? '"'"'/usr/bin/tunnel-on'"'"' : '"'"'/usr/bin/tunnel-off'"'"', [], null)"
    print "                            .then(function() {"
    print "                                st.textContent = on ? '"'"'🟢 Туннель ВКЛ'"'"' : '"'"'⚫ Туннель ВЫКЛ'"'"';"
    print "                                st.style.color = on ? '"'"'#3fb950'"'"' : '"'"'#8b949e'"'"';"
    print "                                event.target.textContent = on ? '"'"'⏹ Выкл туннель'"'"' : '"'"'▶ Вкл туннель'"'"';"
    print "                            });"
    print "                    })"
    print "                }, '"'"'▶ Вкл туннель'"'"')"
    print "            ])"
    next
}
{ print }
' "$F" > "$T" && mv "$T" "$F"
    echo ">>> Кнопка туннеля добавлена!"
else
    echo ">>> Кнопка уже есть или файл не найден."
fi

# ── 5. Init скрипт ───────────────────────────────────────
echo ">>> Шаг 5: Init скрипт..."
wget -qO /etc/init.d/olcrtc "https://github.com/margin400-pixel/olcrtc.bin/releases/download/olcrtcARMv8/olcrtc_init.sh" 2>/dev/null
if [ $? -ne 0 ] || [ ! -s /etc/init.d/olcrtc ]; then
    # Записываем через printf если wget не сработал
    printf '%s\n' '#!/bin/sh /etc/rc.common' 'USE_PROCD=1' 'START=95' 'STOP=10' '' 'PIDFILE=/var/run/olcrtc.pid' 'LOGTAG="olcrtc"' 'CFGFILE=/tmp/olcrtc-runtime.yaml' '' 'start_service() {' '    local binary carrier transport room_id client_id key' '    local socks_host socks_port socks_user socks_pass dns debug' '    binary="/usr/bin/olcrtc"' '    config_load olcrtc' '    config_get carrier    config carrier    "jitsi"' '    config_get transport  config transport  "datachannel"' '    config_get room_id    config room_id    ""' '    config_get client_id  config client_id  ""' '    config_get key        config key        ""' '    config_get socks_host config socks_host "0.0.0.0"' '    config_get socks_port config socks_port "1080"' '    config_get socks_user config socks_user "user"' '    config_get socks_pass config socks_pass "pass"' '    config_get dns        config dns        "8.8.8.8:53"' '    config_get debug      config debug      "0"' '    [ -z "$room_id" ] || [ -z "$key" ] && { logger -t "$LOGTAG" "Ошибка: не заданы Room ID или ключ"; return 1; }' '    [ ! -x "$binary" ] && { logger -t "$LOGTAG" "Ошибка: бинарник не найден"; return 1; }' '    if [ "$carrier" = "jitsi" ]; then' '        case "$room_id" in http://*|https://*) : ;; *) room_id="https://jitsi.iconsoft.ru/$room_id" ;; esac' '    fi' '    logger -t "$LOGTAG" "Запуск: carrier=$carrier transport=$transport порт=$socks_port"' '    mkdir -p /tmp/olcrtc-data' '    printf "mode: cnc\nlink: direct\nauth:\n  provider: '"'"'%s'"'"'\nroom:\n  id: '"'"'%s'"'"'\ncrypto:\n  key: '"'"'%s'"'"'\nnet:\n  transport: '"'"'%s'"'"'\n  dns: '"'"'%s'"'"'\nsocks:\n  host: '"'"'%s'"'"'\n  port: %s\n  user: '"'"'%s'"'"'\n  pass: '"'"'%s'"'"'\ndata: '"'"'/tmp/olcrtc-data'"'"'\n" "$carrier" "$room_id" "$key" "$transport" "$dns" "$socks_host" "$socks_port" "$socks_user" "$socks_pass" > /tmp/olcrtc-runtime.yaml' '    [ "$debug" = "1" ] && echo "debug: true" >> /tmp/olcrtc-runtime.yaml' '    procd_open_instance' '    procd_set_param command "/usr/bin/olcrtc" "/tmp/olcrtc-runtime.yaml"' '    procd_set_param respawn 3600 5 0' '    procd_set_param stdout 1' '    procd_set_param stderr 1' '    procd_set_param pidfile "/var/run/olcrtc.pid"' '    procd_close_instance' '}' '' 'stop_service() { logger -t "olcrtc" "Остановка клиента"; rm -f /tmp/olcrtc-runtime.yaml; }' 'service_triggers() { procd_add_reload_trigger "olcrtc"; }' 'reload_service() { stop; start; }' > /etc/init.d/olcrtc
fi
chmod +x /etc/init.d/olcrtc
echo ">>> Init скрипт установлен."

# ── 6. tun2socks ─────────────────────────────────────────
echo ">>> Шаг 6: Установка tun2socks..."
opkg install tun2socks luci-proto-tun2socks 2>/dev/null
echo ">>> tun2socks установлен."

# ── 7. Скрипты туннеля ───────────────────────────────────
echo ">>> Шаг 7: Скрипты туннеля..."

printf '#!/bin/sh\nGW="192.168.8.1"\nDEV="eth2"\nVPS="195.133.39.84"\nJITSI_HOST=$(grep "id:" /tmp/olcrtc-runtime.yaml 2>/dev/null | sed '"'"'s|.*https\\?://||;s|/.*||'"'"')\nif ! pgrep -f tun2socks > /dev/null; then\n    ip tuntap add dev tun0 mode tun 2>/dev/null\n    ip link set tun0 up 2>/dev/null\n    ip addr add 198.18.0.1/15 dev tun0 2>/dev/null\n    tun2socks -device tun0 -proxy socks5://user:pass@127.0.0.1:1080 &\n    sleep 3\nfi\necho 1 > /proc/sys/net/ipv4/ip_forward\nnft add table inet tun_nat 2>/dev/null\nnft add chain inet tun_nat postrouting '"'"'{ type nat hook postrouting priority 100; }'"'"' 2>/dev/null\nnft add rule inet tun_nat postrouting oifname "tun0" masquerade 2>/dev/null\nnft add rule inet fw4 forward_lan oifname "tun0" accept 2>/dev/null\nip route add $VPS via $GW dev $DEV 2>/dev/null\nif [ -n "$JITSI_HOST" ]; then\n    for IP in $(nslookup $JITSI_HOST 2>/dev/null | grep Address | grep -v '"'"'#'"'"' | awk '"'"'{print $2}'"'"' | grep -v '"'"':'"'"' | grep -v '"'"'^127\\.'"'"'); do\n        ip route add $IP via $GW dev $DEV 2>/dev/null\n    done\nfi\nip route del default via $GW dev $DEV 2>/dev/null\nip route del default proto static 2>/dev/null\nip route replace default dev tun0 metric 1\necho "Туннель ВКЛЮЧЁН"\n' > /usr/bin/tunnel-on

printf '#!/bin/sh\nGW="192.168.8.1"\nip route del default dev tun0 2>/dev/null\nip route add default via $GW dev eth2 2>/dev/null\necho "Туннель ВЫКЛЮЧЕН"\n' > /usr/bin/tunnel-off

chmod +x /usr/bin/tunnel-on /usr/bin/tunnel-off
echo ">>> Скрипты туннеля созданы."

# ── 8. Перезапуск UI ─────────────────────────────────────
/etc/init.d/uhttpd restart 2>/dev/null

echo ""
echo "=== Установка завершена! ==="
echo "1. LuCI -> Services -> OlcRTC"
echo "2. Выбери Jitsi, укажи Room ID и ключ"
echo "3. Нажми Старт"
echo "4. Кнопка Вкл/Выкл туннель в панели"
