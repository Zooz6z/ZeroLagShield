#!/system/bin/sh
SKIPUNZIP=0

DATA_DIR="/data/adb/zerolag_shield"

ui_print "========================================="
ui_print "  ZeroLag Shield v1.1.1"
ui_print "  Universal Parser + Per-App Bypass"
ui_print "========================================="

mkdir -p "$DATA_DIR"

[ ! -f "$DATA_DIR/config.sh" ] && cp "$MODPATH/defaults/config.sh" "$DATA_DIR/config.sh"
# Auto-migrate deprecated legacy hagezi hosts URL to live 2026 sources
if [ ! -f "$DATA_DIR/sources.txt" ] || grep -q "hosts/light.txt" "$DATA_DIR/sources.txt" 2>/dev/null; then
    cp "$MODPATH/defaults/sources.txt" "$DATA_DIR/sources.txt"
    ui_print "- Updated blocklist sources to live 2026 URLs."
fi
[ ! -f "$DATA_DIR/blacklist.txt" ] && cp "$MODPATH/defaults/blacklist.txt" "$DATA_DIR/blacklist.txt"
[ ! -f "$DATA_DIR/whitelist.txt" ] && cp "$MODPATH/defaults/whitelist.txt" "$DATA_DIR/whitelist.txt"
[ ! -f "$DATA_DIR/bypass_apps.txt" ] && cp "$MODPATH/defaults/bypass_apps.txt" "$DATA_DIR/bypass_apps.txt"
[ ! -f "$DATA_DIR/doh_ips.txt" ] && cp "$MODPATH/defaults/doh_ips.txt" "$DATA_DIR/doh_ips.txt"

chmod 0755 "$MODPATH/scripts/shield.sh"
chmod 0755 "$MODPATH/post-fs-data.sh"
chmod 0755 "$MODPATH/service.sh"
chmod 0755 "$MODPATH/action.sh"
chmod 0755 "$MODPATH/uninstall.sh"

if [ ! -f "$DATA_DIR/hosts" ]; then
    ui_print "- Building initial offline hosts seed..."
    sh "$MODPATH/scripts/shield.sh" seed
fi

ui_print "- Ready! Open WebUI and tap Update Blocklists."
ui_print "========================================="
