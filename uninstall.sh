#!/system/bin/sh
MODDIR="${0%/*}"
DATA_DIR="/data/adb/zerolag_shield"

sh "$MODDIR/scripts/shield.sh" flush 2>/dev/null || true
sh "$MODDIR/scripts/shield.sh" unmount 2>/dev/null || true
for pkg in com.miui.msa.global com.miui.analytics; do
    pm enable "$pkg" >/dev/null 2>&1 || true
done
rm -rf "$DATA_DIR"
