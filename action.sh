#!/system/bin/sh
MODDIR="${0%/*}"
echo "=== ZeroLag Shield v1.1.1 Action ==="
sh "$MODDIR/scripts/shield.sh" update
sh "$MODDIR/scripts/shield.sh" apply
echo "=== Done! ==="
