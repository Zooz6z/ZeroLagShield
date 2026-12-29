# ZeroLag Shield v1.1.1 (KernelSU Next / Magisk / APatch)

All-in-one root ad-blocking, anti-bypass, and per-app UID bypass module with zero VPN slot usage and zero latency.

## What's Fixed in v1.1.1
- **Universal Blocklist Parser:** Parses both standard Hosts (`0.0.0.0 domain`) and Adblock (`||domain^`) formats, migrating HaGeZi to the live 2026 `adblock/pro.txt` feed + OISD + StevenBlack.
- **Fast Awk Whitelist Engine:** Replaced `grep -Fvx -f` with single-pass BusyBox `awk` hash filtering so 200k+ domains build reliably in under a second on Android.
- **WebUI Layout Fix:** Fixed button overflow in the Whitelist/Blacklist input row on narrow mobile screens.
