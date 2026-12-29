#!/system/bin/sh
SKIPUNZIP=0

DATA_DIR="/data/adb/zerolag_shield"

ui_print "========================================="
ui_print "  ZeroLag Shield v1.0.0"
ui_print "  All-in-One Ad & Anti-Bypass Module"
ui_print "========================================="

mkdir -p "$DATA_DIR"

[ ! -f "$DATA_DIR/config.sh" ] && cp "$MODPATH/defaults/config.sh" "$DATA_DIR/config.sh"
[ ! -f "$DATA_DIR/sources.txt" ] && cp "$MODPATH/defaults/sources.txt" "$DATA_DIR/sources.txt"
[ ! -f "$DATA_DIR/blacklist.txt" ] && cp "$MODPATH/defaults/blacklist.txt" "$DATA_DIR/blacklist.txt"
[ ! -f "$DATA_DIR/whitelist.txt" ] && cp "$MODPATH/defaults/whitelist.txt" "$DATA_DIR/whitelist.txt"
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

ui_print "- Persistent config: $DATA_DIR"
ui_print "- WebUI ready inside KernelSU / MMRL!"
ui_print ""
ui_print "[!] KernelSU Tip: Disable 'Umount modules' for"
ui_print "    Brave / Chrome / Android System WebView"
ui_print "    so browsers use the systemless hosts file."
ui_print "========================================="
