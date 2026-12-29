#!/system/bin/sh
# ZeroLag Shield v1.1.1 Core Engine (Universal Hosts/Adblock Parser + Anti-Bypass iptables + Per-App UID Bypass)

PATH="/data/adb/ksu/bin:/data/adb/ap/bin:/data/adb/magisk:/system/bin:/vendor/bin:$PATH"
export PATH

MODDIR="${0%/*}/.."
DATA_DIR="/data/adb/zerolag_shield"
CONFIG_FILE="$DATA_DIR/config.sh"
HOSTS_FILE="$DATA_DIR/hosts"
WHITELIST_FILE="$DATA_DIR/whitelist.txt"
BLACKLIST_FILE="$DATA_DIR/blacklist.txt"
BYPASS_APPS_FILE="$DATA_DIR/bypass_apps.txt"
SOURCES_FILE="$DATA_DIR/sources.txt"
DOH_FILE="$DATA_DIR/doh_ips.txt"
LOG_FILE="$DATA_DIR/shield.log"

[ -f "$CONFIG_FILE" ] && . "$CONFIG_FILE"
[ ! -f "$BYPASS_APPS_FILE" ] && : > "$BYPASS_APPS_FILE"

log() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $1" >> "$LOG_FILE"
}

find_busybox() {
    for bb in /data/adb/ksu/bin/busybox /data/adb/ap/bin/busybox /data/adb/magisk/busybox /system/bin/busybox; do
        if [ -x "$bb" ]; then
            echo "$bb"
            return 0
        fi
    done
    echo ""
}

BB="$(find_busybox)"

run_awk() {
    if [ -n "$BB" ]; then
        "$BB" awk "$@"
    else
        awk "$@"
    fi
}

get_pkg_uid() {
    pkg="$1"
    uid=""
    if [ -r /data/system/packages.list ]; then
        uid="$(run_awk -v p="$pkg" '$1 == p { print $2; exit }' /data/system/packages.list 2>/dev/null)"
    fi
    if [ -z "$uid" ] && command -v dumpsys >/dev/null 2>&1; then
        uid="$(dumpsys package "$pkg" 2>/dev/null | run_awk '/userId=/ { sub(/.*userId=/, ""); sub(/[^0-9].*/, ""); print; exit }')"
    fi
    echo "$uid"
}

fetch_url() {
    url="$1"
    out="$2"
    rm -f "$out"
    if command -v curl >/dev/null 2>&1; then
        curl -fsSL --connect-timeout 15 --max-time 90 -A "ZeroLagShield/1.1" "$url" -o "$out" && [ -s "$out" ] && return 0
        curl -kfsSL --connect-timeout 15 --max-time 90 -A "ZeroLagShield/1.1" "$url" -o "$out" && [ -s "$out" ] && return 0
    fi
    if [ -n "$BB" ]; then
        "$BB" wget -q --no-check-certificate -T 45 -O "$out" "$url" && [ -s "$out" ] && return 0
    elif command -v wget >/dev/null 2>&1; then
        wget -q --no-check-certificate -T 45 -O "$out" "$url" && [ -s "$out" ] && return 0
    fi
    return 1
}

mount_hosts() {
    [ "$ENABLE_HOSTS" != "1" ] && return 0
    [ ! -f "$HOSTS_FILE" ] && return 1

    chmod 0644 "$HOSTS_FILE"
    chcon u:object_r:system_file:s0 "$HOSTS_FILE" 2>/dev/null || true

    if ! grep -q "zerolag_shield/hosts" /proc/mounts 2>/dev/null; then
        mount --bind "$HOSTS_FILE" /system/etc/hosts 2>/dev/null || \
        mount -o bind "$HOSTS_FILE" /system/etc/hosts 2>/dev/null
    fi
    log "Hosts bind-mount verified."
}

unmount_hosts() {
    umount -l /system/etc/hosts 2>/dev/null || true
    log "Hosts unmounted."
}

flush_iptables() {
    for tool in iptables ip6tables; do
        command -v "$tool" >/dev/null 2>&1 || continue
        "$tool" -t nat -D OUTPUT -j ZLS_DNS 2>/dev/null || true
        "$tool" -t nat -F ZLS_DNS 2>/dev/null || true
        "$tool" -t nat -X ZLS_DNS 2>/dev/null || true

        "$tool" -D OUTPUT -j ZLS_FILTER 2>/dev/null || true
        "$tool" -F ZLS_FILTER 2>/dev/null || true
        "$tool" -X ZLS_FILTER 2>/dev/null || true
    done
    log "Flushed ZLS iptables chains."
}

collect_bypass_uids() {
    [ ! -f "$BYPASS_APPS_FILE" ] && return 0
    while IFS= read -r pkg; do
        pkg="$(echo "$pkg" | sed 's/#.*//g' | tr -d ' \t\r')"
        [ -z "$pkg" ] && continue
        uid="$(get_pkg_uid "$pkg")"
        case "$uid" in
            ''|*[!0-9]*) continue ;;
            *) echo "$uid" ;;
        esac
    done < "$BYPASS_APPS_FILE" | sort -u
}

apply_iptables() {
    flush_iptables
    BYPASS_UIDS="$(collect_bypass_uids)"

    if [ "$ENABLE_FORCEDNS" = "1" ] && [ -n "$DNS_UPSTREAM_V4" ]; then
        if command -v iptables >/dev/null 2>&1; then
            iptables -t nat -N ZLS_DNS 2>/dev/null || iptables -t nat -F ZLS_DNS
            iptables -t nat -A ZLS_DNS -m owner --uid-owner 0 -j RETURN
            for uid in $BYPASS_UIDS; do
                iptables -t nat -A ZLS_DNS -m owner --uid-owner "$uid" -j RETURN 2>/dev/null || true
            done
            iptables -t nat -A ZLS_DNS -d 127.0.0.0/8 -j RETURN
            iptables -t nat -A ZLS_DNS -d 192.168.0.0/16 -j RETURN
            iptables -t nat -A ZLS_DNS -d 10.0.0.0/8 -j RETURN
            iptables -t nat -A ZLS_DNS -p udp --dport 53 -j DNAT --to-destination "${DNS_UPSTREAM_V4}:53"
            iptables -t nat -A ZLS_DNS -p tcp --dport 53 -j DNAT --to-destination "${DNS_UPSTREAM_V4}:53"
            iptables -t nat -I OUTPUT 1 -j ZLS_DNS
            log "ForceDNS enabled -> $DNS_UPSTREAM_V4"
        fi
    fi

    if [ "$ENABLE_DOH_BLOCK" = "1" ] || [ "$ENABLE_QUIC_BLOCK" = "1" ]; then
        if command -v iptables >/dev/null 2>&1; then
            iptables -N ZLS_FILTER 2>/dev/null || iptables -F ZLS_FILTER
            iptables -A ZLS_FILTER -m owner --uid-owner 0 -j RETURN
            for uid in $BYPASS_UIDS; do
                iptables -A ZLS_FILTER -m owner --uid-owner "$uid" -j RETURN 2>/dev/null || true
            done

            if [ "$ENABLE_DOH_BLOCK" = "1" ] && [ -f "$DOH_FILE" ]; then
                while IFS= read -r ip; do
                    ip="$(echo "$ip" | sed 's/#.*//g' | tr -d ' \t\r')"
                    [ -z "$ip" ] && continue
                    iptables -A ZLS_FILTER -d "$ip" -p tcp --dport 443 -j REJECT --reject-with tcp-reset 2>/dev/null || \
                    iptables -A ZLS_FILTER -d "$ip" -p tcp --dport 443 -j DROP
                    iptables -A ZLS_FILTER -d "$ip" -p udp --dport 443 -j DROP
                    iptables -A ZLS_FILTER -d "$ip" -p tcp --dport 853 -j REJECT --reject-with tcp-reset 2>/dev/null || \
                    iptables -A ZLS_FILTER -d "$ip" -p tcp --dport 853 -j DROP
                done < "$DOH_FILE"
                log "DoH/DoT Anti-Bypass rules applied."
            fi

            if [ "$ENABLE_QUIC_BLOCK" = "1" ]; then
                iptables -A ZLS_FILTER -p udp --dport 443 -j DROP
                log "QUIC (UDP 443) IPv4 block applied."
            fi

            iptables -I OUTPUT 1 -j ZLS_FILTER
        fi

        if command -v ip6tables >/dev/null 2>&1 && [ "$ENABLE_QUIC_BLOCK" = "1" ]; then
            ip6tables -N ZLS_FILTER 2>/dev/null || ip6tables -F ZLS_FILTER
            ip6tables -A ZLS_FILTER -m owner --uid-owner 0 -j RETURN
            for uid in $BYPASS_UIDS; do
                ip6tables -A ZLS_FILTER -m owner --uid-owner "$uid" -j RETURN 2>/dev/null || true
            done
            ip6tables -A ZLS_FILTER -p udp --dport 443 -j DROP
            ip6tables -I OUTPUT 1 -j ZLS_FILTER
            log "QUIC (UDP 443) IPv6 block applied."
        fi
    fi
}

apply_hyperos_pkgs() {
    mode="$1"
    for pkg in com.miui.msa.global com.miui.analytics; do
        if pm list packages 2>/dev/null | grep -q "package:${pkg}$"; then
            if [ "$mode" = "1" ]; then
                pm disable-user --user 0 "$pkg" >/dev/null 2>&1 || true
            else
                pm enable "$pkg" >/dev/null 2>&1 || true
            fi
        fi
    done
    log "HyperOS ad packages mode set to $mode."
}

# Universal extractor: parses hosts (0.0.0.0/127.0.0.1 d), adblock (||d^), and plain domains
extract_domains() {
    tr -d '\r' < "$1" | run_awk '
        /^[[:space:]]*(#|!|$)/ { next }
        /^@@/ { next }
        {
            d = ""
            if (($1 == "0.0.0.0" || $1 == "127.0.0.1") && NF >= 2) {
                d = $2
            } else if (substr($1, 1, 2) == "||") {
                d = substr($1, 3)
                sub(/\^.*$/, "", d)
                sub(/\/.*$/, "", d)
            } else if (NF == 1 && index($1, ".") > 0 && $1 !~ /[:\/\*]/) {
                d = $1
            }
            if (d != "") {
                d = tolower(d)
                if (d != "localhost" && d != "localhost.localdomain" && d != "local" && d != "0.0.0.0" && d != "broadcasthost" && d !~ /^#/ && d ~ /^[a-z0-9.-]+\.[a-z][a-z]+$/) {
                    print d
                }
            }
        }
    '
}

build_hosts_from_domains() {
    in_domains="$1"
    out_hosts="$2"
    wh_clean="$DATA_DIR/wl_clean.tmp"
    : > "$wh_clean"
    if [ -f "$WHITELIST_FILE" ]; then
        sed 's/#.*//g' "$WHITELIST_FILE" | tr -d '\r' | run_awk 'NF>0 {print tolower($1)}' > "$wh_clean"
    fi

    {
        echo "# ZeroLag Shield Hosts - Updated $(date '+%Y-%m-%d %H:%M:%S')"
        echo "127.0.0.1 localhost"
        echo "::1 ip6-localhost"
        echo "::1 localhost"
        sort -u "$in_domains" | run_awk '
            NR == FNR { wl[$1] = 1; next }
            !($1 in wl) { print "0.0.0.0 " $1 }
        ' "$wh_clean" -
    } > "$out_hosts"
    rm -f "$wh_clean"
}

build_hosts_offline() {
    TMP_RAW="$DATA_DIR/hosts.raw.tmp"
    TMP_OUT="$DATA_DIR/hosts.new.tmp"
    : > "$TMP_RAW"
    [ -f "$BLACKLIST_FILE" ] && extract_domains "$BLACKLIST_FILE" >> "$TMP_RAW"
    build_hosts_from_domains "$TMP_RAW" "$TMP_OUT"
    mv "$TMP_OUT" "$HOSTS_FILE"
    rm -f "$TMP_RAW"
    chmod 0644 "$HOSTS_FILE"
}

add_domain_live() {
    list_type="$1"
    domain="$(echo "$2" | tr 'A-Z' 'a-z' | tr -cd 'a-z0-9.-')"
    [ -z "$domain" ] && { echo "Invalid domain"; return 1; }

    if [ "$list_type" = "whitelist" ]; then
        grep -Fxq "$domain" "$WHITELIST_FILE" 2>/dev/null || echo "$domain" >> "$WHITELIST_FILE"
        if [ -f "$HOSTS_FILE" ]; then
            TMP_H="$DATA_DIR/hosts.wl.tmp"
            run_awk -v d="$domain" '$2 != d { print }' "$HOSTS_FILE" > "$TMP_H" && mv "$TMP_H" "$HOSTS_FILE"
            chmod 0644 "$HOSTS_FILE"
            chcon u:object_r:system_file:s0 "$HOSTS_FILE" 2>/dev/null || true
        fi
        echo "Whitelisted $domain live."
    else
        grep -Fxq "$domain" "$BLACKLIST_FILE" 2>/dev/null || echo "$domain" >> "$BLACKLIST_FILE"
        if [ -f "$HOSTS_FILE" ] && ! grep -Fxq "0.0.0.0 $domain" "$HOSTS_FILE"; then
            echo "0.0.0.0 $domain" >> "$HOSTS_FILE"
        fi
        echo "Blacklisted $domain live."
    fi
    mount_hosts
}

bypass_app() {
    action="$1"
    pkg="$(echo "$2" | tr -cd 'a-zA-Z0-9._-')"
    [ -z "$pkg" ] && { echo "Invalid package"; return 1; }

    if [ "$action" = "add" ]; then
        grep -Fxq "$pkg" "$BYPASS_APPS_FILE" 2>/dev/null || echo "$pkg" >> "$BYPASS_APPS_FILE"
        apply_iptables
        echo "Bypassed app: $pkg"
    else
        TMP_B="$DATA_DIR/bypass.tmp"
        grep -Fvx "$pkg" "$BYPASS_APPS_FILE" 2>/dev/null > "$TMP_B" || : > "$TMP_B"
        mv "$TMP_B" "$BYPASS_APPS_FILE"
        apply_iptables
        echo "Removed bypass for: $pkg"
    fi
}

bypass_preset() {
    preset="$1"
    if [ "$preset" = "gaming" ]; then
        CANDIDATES="jp.konami.pesam com.tencent.ig com.pubg.krmobile com.activision.callofduty.shooter com.dts.freefireth com.dts.freefiremax com.ea.gp.fifamobile com.supercell.clashofclans com.supercell.brawlstars com.riotgames.league.wildrift com.mobile.legends"
    else
        CANDIDATES="com.egyptianbanks.instapay com.telda.app com.fawry.myfawry com.vodafone.vodafonecash com.orange.cash com.etisalat.ecash com.cib.cibmobilebanking com.nbe.alahlymobile com.banquemisr.bmwallet com.valu.app com.klivvr.app"
    fi

    added=0
    for pkg in $CANDIDATES; do
        uid="$(get_pkg_uid "$pkg")"
        if [ -n "$uid" ]; then
            if ! grep -Fxq "$pkg" "$BYPASS_APPS_FILE" 2>/dev/null; then
                echo "$pkg" >> "$BYPASS_APPS_FILE"
                added=$((added + 1))
            fi
        fi
    done
    apply_iptables
    echo "Preset ($preset) applied. Newly bypassed installed apps: $added"
}

list_apps() {
    pm list packages -3 2>/dev/null | sed 's/^package://' | sort | while IFS= read -r pkg; do
        [ -z "$pkg" ] && continue
        if grep -Fxq "$pkg" "$BYPASS_APPS_FILE" 2>/dev/null; then
            echo "${pkg}|1"
        else
            echo "${pkg}|0"
        fi
    done
}

update_hosts() {
    TMP_DIR="$DATA_DIR/tmp_update"
    rm -rf "$TMP_DIR"
    mkdir -p "$TMP_DIR"
    TMP_DOMAINS="$TMP_DIR/domains.txt"
    : > "$TMP_DOMAINS"

    echo "Starting blocklist update..."
    fetched=0
    if [ -f "$SOURCES_FILE" ]; then
        while IFS= read -r url; do
            url="$(echo "$url" | sed 's/#.*//g' | tr -d ' \t\r')"
            [ -z "$url" ] && continue
            echo "Fetching: $url"
            dl="$TMP_DIR/src_${fetched}.txt"
            parsed="$TMP_DIR/parsed_${fetched}.txt"
            if fetch_url "$url" "$dl"; then
                extract_domains "$dl" > "$parsed"
                cnt="$(wc -l < "$parsed" | tr -d ' ')"
                cat "$parsed" >> "$TMP_DOMAINS"
                fetched=$((fetched + 1))
                echo "OK: $cnt domains parsed."
            else
                echo "WARN: Failed to fetch $url"
            fi
        done < "$SOURCES_FILE"
    fi

    [ -f "$BLACKLIST_FILE" ] && extract_domains "$BLACKLIST_FILE" >> "$TMP_DOMAINS"

    if [ ! -s "$TMP_DOMAINS" ]; then
        echo "ERROR: No domains collected; keeping existing hosts."
        rm -rf "$TMP_DIR"
        return 1
    fi

    TMP_FINAL="$TMP_DIR/hosts.final"
    build_hosts_from_domains "$TMP_DOMAINS" "$TMP_FINAL"

    mv "$TMP_FINAL" "$HOSTS_FILE"
    chmod 0644 "$HOSTS_FILE"
    chcon u:object_r:system_file:s0 "$HOSTS_FILE" 2>/dev/null || true

    NOW="$(date '+%Y-%m-%d %H:%M')"
    if grep -q '^LAST_UPDATE=' "$CONFIG_FILE" 2>/dev/null; then
        sed -i "s|^LAST_UPDATE=.*|LAST_UPDATE=\"$NOW\"|" "$CONFIG_FILE"
    else
        echo "LAST_UPDATE=\"$NOW\"" >> "$CONFIG_FILE"
    fi

    rm -rf "$TMP_DIR"
    mount_hosts
    COUNT="$(grep -c '^0\.0\.0\.0 ' "$HOSTS_FILE" 2>/dev/null || echo 0)"
    echo "Done! Total unique blocked domains: $COUNT"
    log "Hosts updated: $COUNT domains."
}

set_config() {
    key="$1"
    val="$2"
    if grep -q "^${key}=" "$CONFIG_FILE" 2>/dev/null; then
        sed -i "s|^${key}=.*|${key}=\"${val}\"|" "$CONFIG_FILE"
    else
        echo "${key}=\"${val}\"" >> "$CONFIG_FILE"
    fi
}

print_status() {
    COUNT="$(grep -c '^0\.0\.0\.0 ' "$HOSTS_FILE" 2>/dev/null || echo 0)"
    BYPASS_COUNT="$(sed 's/#.*//g' "$BYPASS_APPS_FILE" 2>/dev/null | run_awk 'NF>0' | wc -l | tr -d ' ')"
    MOUNTED=0
    grep -q "zerolag_shield/hosts" /proc/mounts 2>/dev/null && MOUNTED=1
    cat <<EOF
{
  "domains": $COUNT,
  "bypass_count": ${BYPASS_COUNT:-0},
  "mounted": $MOUNTED,
  "enable_hosts": ${ENABLE_HOSTS:-1},
  "enable_forcedns": ${ENABLE_FORCEDNS:-1},
  "dns_v4": "${DNS_UPSTREAM_V4:-1.1.1.1}",
  "enable_doh_block": ${ENABLE_DOH_BLOCK:-1},
  "enable_quic_block": ${ENABLE_QUIC_BLOCK:-1},
  "disable_hyperos_pkgs": ${DISABLE_HYPEROS_AD_PKGS:-0},
  "last_update": "${LAST_UPDATE:-Never}"
}
EOF
}

case "$1" in
    mount) mount_hosts ;;
    unmount) unmount_hosts ;;
    apply)
        [ "$ENABLE_HOSTS" = "1" ] && mount_hosts || unmount_hosts
        apply_iptables
        ;;
    flush) flush_iptables ;;
    update) update_hosts ;;
    seed) build_hosts_offline ;;
    add) add_domain_live "$2" "$3" ;;
    bypass_add) bypass_app add "$2" ;;
    bypass_del) bypass_app del "$2" ;;
    bypass_preset) bypass_preset "$2" ;;
    list_apps) list_apps ;;
    set)
        set_config "$2" "$3"
        . "$CONFIG_FILE"
        if [ "$2" = "DISABLE_HYPEROS_AD_PKGS" ]; then
            apply_hyperos_pkgs "$3"
        else
            [ "$ENABLE_HOSTS" = "1" ] && mount_hosts || unmount_hosts
            apply_iptables
        fi
        print_status
        ;;
    status) print_status ;;
    *)
        echo "Usage: $0 {mount|unmount|apply|flush|update|seed|add|bypass_add|bypass_del|bypass_preset|list_apps|set|status}"
        exit 1
        ;;
esac
