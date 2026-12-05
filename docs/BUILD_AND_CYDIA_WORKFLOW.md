# Silhouette — Build, Packaging & Cydia Repository Workflow

This guide covers building **Silhouette** on **Windows 11 + WSL2** as a standalone **ARMv7 / iOS 9.3.5** application (`.deb`) installed to `/Applications/Silhouette.app`, and hosting versioned releases on a **GitHub Pages** Cydia repository.

---

## 1. Prerequisites on Windows 11

1. Open an **Administrator PowerShell** and install WSL2 Ubuntu:
   ```powershell
   wsl --install -d Ubuntu
   ```
2. Reboot Windows if prompted, then open **Ubuntu** and create your Linux username/password.
3. Inside WSL2 Ubuntu, run the toolchain setup script from the repository root:
   ```bash
   cd /mnt/c/Users/ganes/.gemini/antigravity/scratch/Silhouette
   bash scripts/setup_wsl_toolchain.sh
   echo 'export THEOS="$HOME/theos"' >> ~/.bashrc
   source ~/.bashrc
   ```

> **Note on `ld64` / ARMv7:** If your installed Linux iOS toolchain fails to link `-arch armv7` (for example, lacking 32-bit `ld-classic` stub generation), verify `$THEOS/toolchain/linux/iphone/bin/ld64` or build `cctools-port` from source with 32-bit Mach-O support before proceeding.

---

## 2. Building `libFLAC.a` (ARMv7 Static Library)

Inside WSL2 Ubuntu:

```bash
bash scripts/build_libflac_armv7.sh
```

This downloads Xiph `libFLAC` (`1.3.4` by default), disables `libogg` (`-DWITH_OGG=OFF`), and compiles a C99 static library (`third_party/prebuilt/armv7/lib/libFLAC.a`) targeting `armv7-apple-ios9.0`. The `Makefile` detects `libFLAC.a` automatically and enables `-DSIL_HAS_LIBFLAC=1`.

---

## 3. Building & Verifying the Standalone `.deb`

Inside WSL2 Ubuntu:

```bash
bash scripts/build_deb.sh
```

What `build_deb.sh` produces and verifies:
- **Install path:** `/Applications/Silhouette.app/Silhouette` (no `/Library/MobileSubstrate/` tweak or SpringBoard injection).
- **Architecture:** `Architecture: iphoneos-arm` (32-bit `armv7` Mach-O binary).
- **Minimum OS:** `9.0` (verified for iOS 9.3.5 on iPad 2 A1396).
- **Code Signing:** Fakesigned with `ldid -Sentitlements.plist` (`platform-application` and `com.apple.private.security.no-container`).
- **Maintainer Scripts:** `DEBIAN/postinst` sets `0755` permissions, prepares `/var/mobile/Media/Silhouette/Music`, and runs `uicache` as `mobile` so the icon appears on SpringBoard immediately. `DEBIAN/postrm` runs `uicache` on uninstall.
- **Output:** `packages/com.silhouette.player_<version>_iphoneos-arm.deb`.

### Testing a Local `.deb` Before Publishing
If your iPad 2 has OpenSSH installed on Wi-Fi:
```bash
scp packages/com.silhouette.player_0.1.0-1_iphoneos-arm.deb root@<ipad-ip>:/tmp/
ssh root@<ipad-ip> "dpkg -i /tmp/com.silhouette.player_0.1.0-1_iphoneos-arm.deb && rm /tmp/com.silhouette.player_0.1.0-1_iphoneos-arm.deb"
```

---

## 4. Hosting the Cydia Repository on GitHub Pages (`Y2KN-here/Silhouette-repo`)

The `cydia-repo/` folder is structured as a self-contained APT/Cydia repository.

### One-Time GitHub Pages Setup
1. Initialize git in the project root (if not already) and push to `https://github.com/Y2KN-here/Silhouette-repo`:
   ```bash
   git remote add origin https://github.com/Y2KN-here/Silhouette-repo.git
   ```
2. Publish `cydia-repo/` as the `gh-pages` branch root (recommended so GitHub Pages serves `Release`, `Packages.bz2`, and `debs/` at the site root):
   ```bash
   git subtree push --prefix cydia-repo origin gh-pages
   ```
3. In GitHub **Settings → Pages** for `Y2KN-here/Silhouette-repo`, set **Source** to **Deploy from a branch** → **`gh-pages`** → **`/ (root)`**.
4. On your iPad 2, open **Cydia → Sources → Edit → Add** and enter:
   ```text
   https://y2kn-here.github.io/Silhouette-repo/
   ```
   *(If iOS 9.3.5 Cydia hits a TLS handshake error against modern GitHub Pages HTTPS ciphers, test `http://` vs `https://` or verify with your Cydia TLS/certificate setup; GitHub Pages enforces HTTPS if "Enforce HTTPS" is checked.)*

---

## 5. Shipping Versioned Updates Through Cydia

Cydia detects updates automatically by comparing `Package` + `Version` in `Packages.bz2` against the installed version on the iPad.

To publish a new version (for example, `0.2.0-1`):

1. **Bump versions:**
   - Update `Version:` in `control` (e.g. `0.1.0-1` → `0.2.0-1`).
   - Update `CFBundleShortVersionString` (`0.2.0`) and `CFBundleVersion` (`2`) in `resources/Info.plist`.
   - Add release notes in `cydia-repo/depictions/com.silhouette.player.html`.
2. **Build the new `.deb`:**
   ```bash
   bash scripts/build_deb.sh
   ```
3. **Update the Cydia repository index:**
   ```bash
   bash scripts/publish_cydia_repo.sh
   ```
   This copies the new `.deb` into `cydia-repo/debs/` (retaining older `.deb` files so downgrades remain possible) and regenerates `Packages`, `Packages.bz2`, and `Packages.gz` via `dpkg-scanpackages -m ./debs`.
4. **Commit & push to GitHub Pages:**
   ```bash
   git add cydia-repo control resources/Info.plist
   git commit -m "Release Silhouette 0.2.0-1"
   git push origin main
   git subtree push --prefix cydia-repo origin gh-pages
   ```
   Opening **Cydia → Changes → Refresh** on the iPad 2 will prompt the user to upgrade **Silhouette** cleanly.
