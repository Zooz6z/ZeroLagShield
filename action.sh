#!/system/bin/sh
MODDIR="${0%/*}"
echo "=== ZeroLag Shield Action ==="
sh "$MODDIR/scripts/shield.sh" update
sh "$MODDIR/scripts/shield.sh" apply
echo "=== Done! ==="
