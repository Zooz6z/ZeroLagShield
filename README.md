# ZeroLag Shield (KernelSU Next / Magisk / APatch)

All-in-one root ad-blocking and anti-bypass module with zero VPN slot usage and zero latency.

## Included Layers
- **Systemless Hosts (0ms local blocking):** Bind-mounts `/data/adb/zerolag_shield/hosts` to `/system/etc/hosts` with SELinux context preservation (`u:object_r:system_file:s0`).
- **ForceDNS (`iptables` NAT):** Redirects hardcoded port 53 UDP/TCP queries to your chosen fast upstream DNS (`1.1.1.1`, `9.9.9.9`, or `94.140.14.14`).
- **DoH / DoT & QUIC Anti-Bypass:** Blocks known public DoH/DoT IPs on 443/853 and optionally drops UDP 443 (QUIC) so apps cannot bypass hosts filtering.
- **HyperOS Ad & Telemetry Shield:** Curated Xiaomi/HyperOS ad domains + optional reversible toggle for `com.miui.msa.global` and `com.miui.analytics`.
- **Built-in KernelSU WebUI:** Manage toggles, update blocklists (StevenBlack + Hagezi Light + OISD Small), and edit live whitelist/blacklist without extra home-screen icons.

## Installation
1. Download `ZeroLagShield_v1.0.0_KSU_Magisk.zip` from **Releases** (or Actions Artifacts).
2. Flash in **KernelSU Next**, **APatch**, or **Magisk** and reboot.
3. **KernelSU Tip:** Disable `Umount modules` for Brave, Chrome, and `Android System WebView`.
4. Open the module **WebUI** (or press **Action**) to pull the full online blocklists.
