#!/bin/sh
# Build the Eclipse Linux root filesystem from a Void Linux musl base.
#
# Downloads the Void musl rootfs tarball, installs packages via xbps in a
# chroot, installs dynamod binaries and configs, applies Eclipse branding,
# and prepares the rootfs for ISO packing.
#
# Usage:
#   sudo scripts/build-rootfs.sh [build-dir]
#
# Environment:
#   ECLIPSE_VERSION        - Version string (default: contents of VERSION)
#   VOID_DATE              - Void rootfs tarball date stamp. If unset, the pinned
#                            preferred date is resolved against the mirror index.
#   VOID_SHA256            - Override the pinned Void tarball checksum.
#   ECLIPSE_STRIP_FIRMWARE - If set to 1, remove /usr/lib/firmware for a smaller ISO
#                            (breaks many GPUs/Wi‑Fi). Default: keep firmware for Wayland/KMS.
#   ECLIPSE_ALLOW_SHELL_INSTALLER - Set to 1 to explicitly allow the legacy
#                            scripts/eclipse-install fallback when the Rust
#                            installer binary is missing. Default: fail.
#   ECLIPSE_ALLOW_UNVERIFIED_DYNAMOD - Set to 1 to allow a dynamod/ tree that is
#                            not a git checkout (revision cannot be verified).

set -e

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
BUILD_DIR="${1:-$PROJECT_ROOT/build}"
ROOTFS="$BUILD_DIR/rootfs"
CACHE_DIR="$BUILD_DIR/.cache"
CHECKSUM_FILE="$PROJECT_ROOT/config/checksums.sha256"
DYNAMOD_REF_FILE="$PROJECT_ROOT/.dynamod-rev"

VOID_ARCH="x86_64"
VOID_LIBC="musl"
VOID_MIRROR="${VOID_MIRROR:-https://repo-default.voidlinux.org/live/current}"
VOID_PREFERRED_DATE="20250202"
VOID_DATE="${VOID_DATE:-}"
VOID_SHA256="${VOID_SHA256:-}"

if [ -z "${ECLIPSE_VERSION:-}" ]; then
    if [ ! -f "$PROJECT_ROOT/VERSION" ]; then
        echo "ERROR: $PROJECT_ROOT/VERSION is missing and ECLIPSE_VERSION is not set." >&2
        exit 1
    fi
    ECLIPSE_VERSION="$(tr -d '[:space:]' < "$PROJECT_ROOT/VERSION")"
fi
case "$ECLIPSE_VERSION" in
    ""|*[!0-9A-Za-z._+-]*)
        echo "ERROR: Invalid ECLIPSE_VERSION '$ECLIPSE_VERSION'. Use letters, digits, '.', '_', '+' or '-'." >&2
        exit 1
        ;;
esac
ECLIPSE_STRIP_FIRMWARE="${ECLIPSE_STRIP_FIRMWARE:-0}"
ECLIPSE_ALLOW_SHELL_INSTALLER="${ECLIPSE_ALLOW_SHELL_INSTALLER:-0}"

if [ ! -f "$DYNAMOD_REF_FILE" ]; then
    echo "ERROR: $DYNAMOD_REF_FILE is missing." >&2
    exit 1
fi
DYNAMOD_REF="$(tr -d '[:space:]' < "$DYNAMOD_REF_FILE")"

DYNAMOD_DIR="$PROJECT_ROOT/dynamod"
ZIG_OUT="$DYNAMOD_DIR/zig/zig-out/bin"
CARGO_OUT="$(if [ -d "$DYNAMOD_DIR/rust/target/x86_64-unknown-linux-musl/release" ]; then
    echo "$DYNAMOD_DIR/rust/target/x86_64-unknown-linux-musl/release"
else
    echo "$DYNAMOD_DIR/rust/target/release"
fi)"

# ============================================================
# Helpers
# ============================================================
checksum_for() {
    awk -v f="$1" '$2 == f { print $1; exit }' "$CHECKSUM_FILE"
}

verify_sha256() {
    _file="$1"
    _expected="$2"
    _label="$3"
    if [ -z "$_expected" ]; then
        echo "ERROR: No pinned SHA-256 for $_label. Add it to config/checksums.sha256." >&2
        exit 1
    fi
    _actual="$(sha256sum "$_file" | awk '{ print $1 }')"
    if [ "$_actual" != "$_expected" ]; then
        echo "ERROR: SHA-256 mismatch for $_label ($_file)" >&2
        echo "  expected: $_expected" >&2
        echo "  actual:   $_actual" >&2
        echo "  Refusing to continue with an unverified download." >&2
        exit 1
    fi
    echo "  Verified $_label: $_actual"
}

fetch_url() {
    _url="$1"
    _out="$2"
    _tmp="${_out}.part"
    rm -f "$_tmp"
    if command -v curl >/dev/null 2>&1; then
        curl -fsSL --retry 3 -o "$_tmp" "$_url" || {
            rm -f "$_tmp"
            echo "ERROR: Download failed: $_url" >&2
            exit 1
        }
    elif command -v wget >/dev/null 2>&1; then
        wget -q --tries=3 -O "$_tmp" "$_url" || {
            rm -f "$_tmp"
            echo "ERROR: Download failed: $_url" >&2
            exit 1
        }
    else
        echo "ERROR: wget or curl required" >&2
        exit 1
    fi
    mv "$_tmp" "$_out"
}

download_verified() {
    _url="$1"
    _dest="$2"
    _expected="$3"
    _label="$4"
    if [ -f "$_dest" ]; then
        verify_sha256 "$_dest" "$_expected" "$_label (cached)"
        return 0
    fi
    echo "  Downloading $_label..."
    echo "    URL: $_url"
    fetch_url "$_url" "${_dest}.download"
    verify_sha256 "${_dest}.download" "$_expected" "$_label"
    mv "${_dest}.download" "$_dest"
}

print_available_dates() {
    if [ -z "$AVAILABLE_DATES" ]; then
        echo "  (no x86_64 musl rootfs tarballs found at $VOID_MIRROR/)"
    else
        printf '%s\n' "$AVAILABLE_DATES" | sed 's/^/  /'
    fi
}

render_template() {
    sed "s|@ECLIPSE_VERSION@|${ECLIPSE_VERSION}|g" "$1" > "$2"
}

# ============================================================
# Checks
# ============================================================
echo "=== Eclipse Linux Rootfs Builder ==="
echo "Output:  $ROOTFS"
echo "Version: $ECLIPSE_VERSION"
echo "dynamod: $DYNAMOD_REF"
echo ""

if [ "$(id -u)" -ne 0 ]; then
    echo "ERROR: This script requires root (for chroot, mount)."
    echo "  Run: sudo $0 $*"
    exit 1
fi

if [ ! -f "$CHECKSUM_FILE" ]; then
    echo "ERROR: $CHECKSUM_FILE is missing." >&2
    exit 1
fi
for cmd in sha256sum tar unzip git; do
    if ! command -v "$cmd" >/dev/null 2>&1; then
        echo "ERROR: $cmd is required." >&2
        exit 1
    fi
done
if ! command -v curl >/dev/null 2>&1 && ! command -v wget >/dev/null 2>&1; then
    echo "ERROR: wget or curl required" >&2
    exit 1
fi

for bin in "$ZIG_OUT/dynamod-init" \
           "$CARGO_OUT/dynamod-svmgr" \
           "$CARGO_OUT/dynamodctl" \
           "$CARGO_OUT/dynamod-logd"; do
    if [ ! -f "$bin" ]; then
        echo "ERROR: $bin not found. Run 'make dynamod' first."
        exit 1
    fi
done

if [ -d "$DYNAMOD_DIR/.git" ]; then
    DYNAMOD_COMMIT="$(git -C "$DYNAMOD_DIR" rev-parse HEAD 2>/dev/null || echo unknown)"
    if [ "$DYNAMOD_COMMIT" != "$DYNAMOD_REF" ]; then
        echo "ERROR: dynamod is at $DYNAMOD_COMMIT, expected pinned $DYNAMOD_REF." >&2
        echo "  Run 'make dynamod-fetch' to check out the pinned revision." >&2
        exit 1
    fi
elif [ "${ECLIPSE_ALLOW_UNVERIFIED_DYNAMOD:-0}" = "1" ]; then
    DYNAMOD_COMMIT="unverified"
    echo "WARNING: dynamod/ is not a git checkout; pinned revision $DYNAMOD_REF cannot be verified." >&2
else
    echo "ERROR: dynamod/ is not a git checkout; cannot verify pinned revision $DYNAMOD_REF." >&2
    echo "  Run 'make dynamod-fetch', or set ECLIPSE_ALLOW_UNVERIFIED_DYNAMOD=1 to continue anyway." >&2
    exit 1
fi

# ============================================================
# Resolve Void rootfs date against the mirror index
# ============================================================
mkdir -p "$CACHE_DIR"
echo "Resolving Void Linux rootfs date..."
fetch_url "${VOID_MIRROR}/" "$CACHE_DIR/void-live-index.html"
AVAILABLE_DATES="$(grep -oE "void-${VOID_ARCH}-${VOID_LIBC}-ROOTFS-[0-9]{8}\.tar\.xz" "$CACHE_DIR/void-live-index.html" \
    | sed -E 's/^.*ROOTFS-([0-9]{8})\.tar\.xz$/\1/' \
    | sort -u)"

if [ -n "$VOID_DATE" ]; then
    case "$VOID_DATE" in
        [0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9]) ;;
        *)
            echo "ERROR: VOID_DATE=$VOID_DATE is not a YYYYMMDD date." >&2
            exit 1
            ;;
    esac
    if ! printf '%s\n' "$AVAILABLE_DATES" | grep -qx "$VOID_DATE"; then
        echo "ERROR: VOID_DATE=$VOID_DATE is not available at $VOID_MIRROR/" >&2
        echo "Available dates:" >&2
        print_available_dates >&2
        exit 1
    fi
    echo "Using requested Void rootfs date: $VOID_DATE"
else
    if printf '%s\n' "$AVAILABLE_DATES" | grep -qx "$VOID_PREFERRED_DATE"; then
        VOID_DATE="$VOID_PREFERRED_DATE"
        echo "Using preferred Void rootfs date: $VOID_DATE"
    else
        echo "ERROR: preferred Void rootfs date $VOID_PREFERRED_DATE is no longer available." >&2
        echo "Available dates at $VOID_MIRROR/:" >&2
        print_available_dates >&2
        echo "Set VOID_DATE=<date> and provide/update its SHA-256 in config/checksums.sha256 (or VOID_SHA256)." >&2
        exit 1
    fi
fi

VOID_ROOTFS="void-${VOID_ARCH}-${VOID_LIBC}-ROOTFS-${VOID_DATE}.tar.xz"
VOID_URL="${VOID_MIRROR}/${VOID_ROOTFS}"

EXPECTED_VOID_SHA="$VOID_SHA256"
if [ -z "$EXPECTED_VOID_SHA" ]; then
    EXPECTED_VOID_SHA="$(checksum_for "$VOID_ROOTFS")"
fi
if [ -z "$EXPECTED_VOID_SHA" ]; then
    echo "No pinned checksum for $VOID_ROOTFS; falling back to $VOID_MIRROR/sha256sum.txt" >&2
    fetch_url "${VOID_MIRROR}/sha256sum.txt" "$CACHE_DIR/void-sha256sum.txt"
    EXPECTED_VOID_SHA="$(awk -v f="$VOID_ROOTFS" '$1 == "SHA256" && $2 == "(" f ")" && $3 == "=" { print $4; exit }' "$CACHE_DIR/void-sha256sum.txt")"
fi
if [ -z "$EXPECTED_VOID_SHA" ]; then
    echo "ERROR: No SHA-256 available for $VOID_ROOTFS." >&2
    echo "  Add it to config/checksums.sha256 or set VOID_SHA256." >&2
    exit 1
fi

# ============================================================
# Download and verify Void rootfs
# ============================================================
download_verified "$VOID_URL" "$CACHE_DIR/$VOID_ROOTFS" "$EXPECTED_VOID_SHA" "Void rootfs ($VOID_ROOTFS)"

# ============================================================
# Extract rootfs
# ============================================================
if [ -d "$ROOTFS" ]; then
    echo "Removing old rootfs..."
    rm -rf "$ROOTFS"
fi

mkdir -p "$ROOTFS"
echo "Extracting Void rootfs..."
tar xJf "$CACHE_DIR/$VOID_ROOTFS" -C "$ROOTFS"

# ============================================================
# Chroot: install packages
# ============================================================
echo "Setting up chroot..."
cp /etc/resolv.conf "$ROOTFS/etc/resolv.conf" 2>/dev/null || \
    echo "nameserver 8.8.8.8" > "$ROOTFS/etc/resolv.conf"

mount --bind /proc "$ROOTFS/proc"
mount --bind /dev  "$ROOTFS/dev"
mount --bind /sys  "$ROOTFS/sys"

chroot_cleanup() {
    set +e
    umount "$ROOTFS/proc" 2>/dev/null
    umount "$ROOTFS/dev"  2>/dev/null
    umount "$ROOTFS/sys"  2>/dev/null
}
trap chroot_cleanup EXIT

echo "Updating xbps..."
chroot "$ROOTFS" xbps-install -Syu xbps -y

echo "Installing packages..."
# Notes:
#   - 'grub' on Void includes i386-pc modules (no separate grub-i386-pc package)
#   - eudev is already in the Void musl rootfs, so skip it to avoid "already installed" errors
#   - dosfstools, e2fsprogs, btrfs-progs (and often xfsprogs/parted) ship in the live rootfs tarball;
#     listing them again makes xbps-install exit with "already installed".
chroot "$ROOTFS" xbps-install -Sy -y \
    linux \
    dbus \
    grub \
    grub-x86_64-efi \
    xfsprogs \
    parted \
    dialog \
    rsync \
    kmod \
    iproute2 \
    iputils \
    kbd \
    tzdata \
    util-linux \
    busybox \
    ca-certificates \
    niri \
    seatd \
    mesa \
    mesa-dri \
    mesa-libgallium \
    libgbm \
    libinput \
    xkeyboard-config \
    dejavu-fonts-ttf \
    alacritty \
    fuzzel \
    Waybar \
    xwayland-satellite \
    wlogout \
    mako \
    swaylock \
    swappy \
    swaybg \
    wl-clipboard \
    cliphist \
    polkit-gnome \
    pipewire \
    wireplumber \
    playerctl \
    brightnessctl \
    cava \
    mpv \
    fish-shell \
    starship \
    yazi \
    ranger \
    bottom \
    lazygit \
    tmux \
    lsd \
    zoxide \
    jq \
    python3 \
    NetworkManager \
    network-manager-applet \
    gnome-keyring \
    font-awesome6 \
    greetd \
    tuigreet \
    sudo \
    linux-firmware-amd \
    linux-firmware-intel \
    linux-firmware-nvidia \
    linux-firmware-network

# ============================================================
# Install Nerd Fonts and Bibata cursor theme (versioned + checksum verified)
# ============================================================
echo "Installing Nerd Fonts..."
NERD_FONTS_VER="v3.4.0"
mkdir -p "$ROOTFS/usr/share/fonts/nerd-fonts"
for font in JetBrainsMono FiraCode RobotoMono; do
    FONT_ARCHIVE="${font}.zip"
    FONT_URL="https://github.com/ryanoasis/nerd-fonts/releases/download/${NERD_FONTS_VER}/${FONT_ARCHIVE}"
    FONT_EXPECTED="$(checksum_for "$FONT_ARCHIVE")"
    download_verified "$FONT_URL" "$CACHE_DIR/$FONT_ARCHIVE" "$FONT_EXPECTED" "$font Nerd Font"
    unzip -qo "$CACHE_DIR/$FONT_ARCHIVE" -d "$ROOTFS/usr/share/fonts/nerd-fonts/" '*.ttf'
done

echo "Installing Bibata cursor theme..."
BIBATA_VER="v2.0.7"
BIBATA_ARCHIVE="Bibata-Modern-Classic.tar.xz"
BIBATA_URL="https://github.com/ful1e5/Bibata_Cursor/releases/download/${BIBATA_VER}/${BIBATA_ARCHIVE}"
BIBATA_EXPECTED="$(checksum_for "$BIBATA_ARCHIVE")"
mkdir -p "$ROOTFS/usr/share/icons"
download_verified "$BIBATA_URL" "$CACHE_DIR/$BIBATA_ARCHIVE" "$BIBATA_EXPECTED" "Bibata cursor theme"
tar xJf "$CACHE_DIR/$BIBATA_ARCHIVE" -C "$ROOTFS/usr/share/icons/"

# ============================================================
# Install dynamod binaries
# ============================================================
echo "Installing dynamod binaries..."
install -Dm755 "$ZIG_OUT/dynamod-init"       "$ROOTFS/sbin/dynamod-init"
install -Dm755 "$CARGO_OUT/dynamod-svmgr"    "$ROOTFS/usr/lib/dynamod/dynamod-svmgr"
install -Dm755 "$CARGO_OUT/dynamodctl"        "$ROOTFS/usr/bin/dynamodctl"
install -Dm755 "$CARGO_OUT/dynamod-logd"      "$ROOTFS/usr/lib/dynamod/dynamod-logd"

for bin in dynamod-logind dynamod-sd1bridge dynamod-hostnamed; do
    if [ -f "$CARGO_OUT/$bin" ]; then
        install -Dm755 "$CARGO_OUT/$bin" "$ROOTFS/usr/lib/dynamod/$bin"
    fi
done

# ============================================================
# Install dynamod configs
# ============================================================
echo "Installing dynamod service configs..."
mkdir -p "$ROOTFS/etc/dynamod/services" "$ROOTFS/etc/dynamod/supervisors"

cp "$DYNAMOD_DIR/config/supervisors/"*.toml "$ROOTFS/etc/dynamod/supervisors/"

for svc in fsck remount-root-rw machine-id fstab-mount modules-load \
           bootmisc hostname network sysctl dynamod-logd \
           udev udev-coldplug \
           dynamod-logind dynamod-sd1bridge dynamod-hostnamed; do
    if [ -f "$DYNAMOD_DIR/config/services/${svc}.toml" ]; then
        cp "$DYNAMOD_DIR/config/services/${svc}.toml" "$ROOTFS/etc/dynamod/services/"
    fi
done

# Live ISO uses overlayfs on squashfs; `mount -o remount,rw /` fails on overlay (util-linux
# exits 32) even though the upperdir is writable. That blocked machine-id, dbus, and niri deps.
cat > "$ROOTFS/etc/dynamod/services/remount-root-rw.toml" <<'REMOUNT_RW'
[service]
name = "remount-root-rw"
supervisor = "early-boot"
exec = ["/bin/sh", "-c", "mount -o remount,rw / && exit 0; t=$(findmnt -n -o FSTYPE / 2>/dev/null | head -1); [ \"$t\" = overlay ] && exit 0; exit 1"]
type = "oneshot"

[restart]
policy = "temporary"

[dependencies]
requires = ["fsck"]

[readiness]
type = "none"

[shutdown]
stop-signal = "SIGTERM"
stop-timeout = "3s"
REMOUNT_RW

# D-Bus policy files
mkdir -p "$ROOTFS/usr/share/dbus-1/system.d"
cp "$DYNAMOD_DIR/config/dbus-1/"*.conf "$ROOTFS/usr/share/dbus-1/system.d/" 2>/dev/null || true

# Eclipse-specific overrides: dbus service with /run/dbus mkdir
cat > "$ROOTFS/etc/dynamod/services/dbus.toml" <<'DBUS'
[service]
name = "dbus"
supervisor = "root"
exec = ["/bin/sh", "-c", "mkdir -p /run/dbus && exec /usr/bin/dbus-daemon --system --nofork --nopidfile"]
type = "simple"

[restart]
policy = "permanent"
delay = "1s"
max-restarts = 10
max-restart-window = "60s"

[readiness]
type = "none"
timeout = "10s"

[dependencies]
requires = ["bootmisc", "machine-id"]

[shutdown]
stop-signal = "SIGTERM"
stop-timeout = "5s"
DBUS

# agetty-tty1: use Void's agetty (from util-linux), depend on udev-coldplug
cat > "$ROOTFS/etc/dynamod/services/agetty-tty1.toml" <<'GETTY'
[service]
name = "agetty-tty1"
exec = ["/usr/bin/agetty", "tty1", "38400", "linux"]
type = "simple"

[restart]
policy = "permanent"
delay = "1s"
max-restarts = 10
max-restart-window = "30s"

[dependencies]
after = ["bootmisc", "udev-coldplug"]

[readiness]
type = "none"

[shutdown]
stop-signal = "SIGHUP"
stop-timeout = "3s"
GETTY

# Serial console getty (for QEMU testing)
cat > "$ROOTFS/etc/dynamod/services/agetty-ttyS0.toml" <<'GETTY_S'
[service]
name = "agetty-ttyS0"
exec = ["/usr/bin/agetty", "ttyS0", "115200", "vt100"]
type = "simple"

[restart]
policy = "permanent"
delay = "1s"
max-restarts = 10
max-restart-window = "30s"

[dependencies]
after = ["bootmisc"]

[readiness]
type = "none"

[shutdown]
stop-signal = "SIGHUP"
stop-timeout = "3s"
GETTY_S

# NetworkManager service for desktop networking (WiFi, VPN, etc.)
cat > "$ROOTFS/etc/dynamod/services/NetworkManager.toml" <<'NM'
[service]
name = "NetworkManager"
supervisor = "root"
exec = ["/usr/bin/NetworkManager", "--no-daemon"]
type = "simple"

[restart]
policy = "permanent"
delay = "2s"
max-restarts = 5
max-restart-window = "60s"

[dependencies]
after = ["dbus", "udev-coldplug"]

[readiness]
type = "none"

[shutdown]
stop-signal = "SIGTERM"
stop-timeout = "10s"
NM

# seatd: libseat provider for niri (LIBSEAT_BACKEND=seatd in profile.d).
# SEATD_VTBOUND=0 on the *daemon* avoids hangs in QEMU/virtio where VT-based seat
# activation never completes; libseat then blocks after loading niri config.
cat > "$ROOTFS/etc/dynamod/services/seatd.toml" <<'SEATD'
[service]
name = "seatd"
supervisor = "root"
exec = ["/bin/sh", "-c", "exec env SEATD_VTBOUND=0 /usr/bin/seatd -g _seatd"]
type = "simple"

[restart]
policy = "permanent"
delay = "1s"
max-restarts = 10
max-restart-window = "60s"

[dependencies]
requires = ["udev"]
after = ["udev-coldplug"]

[readiness]
type = "none"
timeout = "10s"

[shutdown]
stop-signal = "SIGTERM"
stop-timeout = "5s"
SEATD

# Default-deny D-Bus system.conf.
# Name ownership and method calls are granted only by per-interface policy
# files from dynamod (/usr/share/dbus-1/system.d), NetworkManager, and other
# packages. Do not restore wildcard own/send or eavesdrop rules.
mkdir -p "$ROOTFS/etc/dbus-1"
cat > "$ROOTFS/etc/dbus-1/system.conf" <<'DBUSCONF'
<!DOCTYPE busconfig PUBLIC "-//freedesktop//DTD D-BUS Bus Configuration 1.0//EN"
  "http://www.freedesktop.org/standards/dbus/1.0/busconfig.dtd">
<busconfig>
  <type>system</type>
  <listen>unix:path=/run/dbus/system_bus_socket</listen>
  <auth>EXTERNAL</auth>
  <policy context="default">
    <!-- All users can connect to the system bus. -->
    <allow user="*"/>
    <!-- Name ownership and method calls must be granted explicitly. -->
    <deny own="*"/>
    <deny send_type="method_call"/>
    <!-- Signals and replies are allowed by default. -->
    <allow send_type="signal"/>
    <allow send_requested_reply="true" send_type="method_return"/>
    <allow send_requested_reply="true" send_type="error"/>
    <!-- Receiving is allowed; eavesdropping is denied below. -->
    <allow receive_type="method_call"/>
    <allow receive_type="method_return"/>
    <allow receive_type="error"/>
    <allow receive_type="signal"/>
    <!-- Allow talking to the bus daemon itself. -->
    <allow send_destination="org.freedesktop.DBus"/>
    <deny send_destination="org.freedesktop.DBus" send_interface="org.freedesktop.DBus" send_member="UpdateActivationEnvironment"/>
    <deny send_destination="org.freedesktop.DBus" send_interface="org.freedesktop.DBus" send_member="StartServiceByName"/>
    <deny send_destination="org.freedesktop.DBus" send_interface="org.freedesktop.DBus" send_member="ListActivatableNames"/>
    <deny send_destination="org.freedesktop.DBus" eavesdrop="true"/>
    <deny eavesdrop="true"/>
  </policy>
  <includedir>system.d</includedir>
  <includedir>/usr/share/dbus-1/system.d</includedir>
</busconfig>
DBUSCONF

# ============================================================
# greetd + niri session (used on installed system, not live)
# ============================================================
echo "Configuring greetd and niri session..."

mkdir -p "$ROOTFS/usr/share/wayland-sessions"
cat > "$ROOTFS/usr/share/wayland-sessions/eclipse-niri.desktop" <<'NIRI_SESSION'
[Desktop Entry]
Name=Eclipse Niri
Comment=Eclipse Linux Niri Wayland Session
Exec=/usr/bin/eclipse-niri-session
Type=Application
DesktopNames=niri
NIRI_SESSION

mkdir -p "$ROOTFS/etc/greetd"
cat > "$ROOTFS/etc/greetd/config.toml" <<'GREETD_CFG'
[terminal]
vt = 1

[default_session]
command = "agreety --cmd /usr/bin/eclipse-niri-session"
user = "_greeter"
GREETD_CFG

# Allow members of wheel group to use sudo
mkdir -p "$ROOTFS/etc/sudoers.d"
cat > "$ROOTFS/etc/sudoers.d/wheel" <<'SUDOERS'
%wheel ALL=(ALL:ALL) ALL
SUDOERS
chmod 440 "$ROOTFS/etc/sudoers.d/wheel"

# ============================================================
# System configuration
# ============================================================
echo "Configuring Eclipse Linux..."

# Branding (rendered from templates so VERSION is the single source)
render_template "$PROJECT_ROOT/config/os-release.in" "$ROOTFS/etc/os-release"
render_template "$PROJECT_ROOT/config/motd.in"      "$ROOTFS/etc/motd"
render_template "$PROJECT_ROOT/config/issue.in"     "$ROOTFS/etc/issue"
chmod 644 "$ROOTFS/etc/os-release" "$ROOTFS/etc/motd" "$ROOTFS/etc/issue"

echo "eclipse" > "$ROOTFS/etc/hostname"
cat > "$ROOTFS/etc/hosts" <<'HOSTS'
127.0.0.1   localhost
::1         localhost
127.0.1.1   eclipse
HOSTS

# Empty root password for live environment
sed -i 's|^root:.*|root::0:0:root:/root:/bin/sh|' "$ROOTFS/etc/passwd"

# /var/run -> /run symlink (required by D-Bus/elogind)
rm -rf "$ROOTFS/var/run" 2>/dev/null
ln -sf /run "$ROOTFS/var/run"

# Required directories
mkdir -p "$ROOTFS/var/log/dynamod" \
         "$ROOTFS/var/lib/dynamod" \
         "$ROOTFS/run" \
         "$ROOTFS/tmp" \
         "$ROOTFS/proc" \
         "$ROOTFS/sys" \
         "$ROOTFS/dev"
chmod 1777 "$ROOTFS/tmp"

# Minimal fstab for live (installer will replace on install)
cat > "$ROOTFS/etc/fstab" <<'FSTAB'
# Eclipse Linux
# This fstab is for the live environment. The installer will generate
# a proper fstab during installation.
FSTAB

touch "$ROOTFS/etc/modules" "$ROOTFS/etc/sysctl.conf"

mkdir -p "$ROOTFS/etc/modules-load.d"
printf '%s\n' 'virtio_gpu' > "$ROOTFS/etc/modules-load.d/eclipse-virtio-gpu.conf"

# Install the Rust TUI installer (built via `make installer`).
# The legacy shell installer requires an explicit opt-in, never a silent fallback.
INSTALLER_BIN="$PROJECT_ROOT/eclipse-installer/target/x86_64-unknown-linux-musl/release/eclipse-installer"
if [ -f "$INSTALLER_BIN" ]; then
    install -Dm755 "$INSTALLER_BIN" "$ROOTFS/usr/bin/eclipse-install"
    ECLIPSE_INSTALLER_KIND="rust"
else
    if [ "$ECLIPSE_ALLOW_SHELL_INSTALLER" != "1" ]; then
        echo "ERROR: Rust installer binary not found at $INSTALLER_BIN" >&2
        echo "  Run 'make installer' to build it." >&2
        echo "  To use the legacy shell fallback explicitly, set ECLIPSE_ALLOW_SHELL_INSTALLER=1." >&2
        exit 1
    fi
    echo "WARNING: ECLIPSE_ALLOW_SHELL_INSTALLER=1; installing the legacy shell fallback." >&2
    install -Dm755 "$PROJECT_ROOT/scripts/eclipse-install" "$ROOTFS/usr/bin/eclipse-install"
    ECLIPSE_INSTALLER_KIND="shell-fallback"
fi
install -Dm755 "$PROJECT_ROOT/scripts/eclipse-niri-session" "$ROOTFS/usr/bin/eclipse-niri-session"

# Reproducibility metadata recorded in the image.
ECLIPSE_SOURCE_COMMIT="$(git -C "$PROJECT_ROOT" rev-parse HEAD 2>/dev/null || echo unknown)"
cat > "$ROOTFS/etc/eclipse-build-info" <<BUILDINFO
ECLIPSE_VERSION=$ECLIPSE_VERSION
ECLIPSE_SOURCE_COMMIT=$ECLIPSE_SOURCE_COMMIT
DYNAMOD_REF=$DYNAMOD_REF
DYNAMOD_COMMIT=$DYNAMOD_COMMIT
VOID_DATE=$VOID_DATE
VOID_ROOTFS_SHA256=$EXPECTED_VOID_SHA
ECLIPSE_INSTALLER=$ECLIPSE_INSTALLER_KIND
BUILDINFO
chmod 644 "$ROOTFS/etc/eclipse-build-info"

# Wayland / niri: use seatd (not logind) for libseat
cat > "$ROOTFS/etc/profile.d/eclipse-wayland.sh" <<'WAYLAND'
export LIBSEAT_BACKEND=seatd
if [ -z "${XDG_RUNTIME_DIR}" ]; then
    XDG_RUNTIME_DIR="/run/user/$(id -u)"
    export XDG_RUNTIME_DIR
fi
if [ ! -d "${XDG_RUNTIME_DIR}" ]; then
    mkdir -m 0700 -p "${XDG_RUNTIME_DIR}" 2>/dev/null || true
fi
WAYLAND
chmod 644 "$ROOTFS/etc/profile.d/eclipse-wayland.sh"

# Shell profile hint for live environment
cat > "$ROOTFS/etc/profile.d/eclipse-live.sh" <<'PROFILE'
if [ -d /run/dynamod/live ]; then
    echo ""
    echo "  Welcome to Eclipse Linux (live environment)"
    echo "  Run 'eclipse-install' to install to disk."
    echo "  Graphical session (tty1): eclipse-niri-session"
    echo "  (or: dbus-run-session niri --session — not plain niri)"
    echo ""
fi
PROFILE
chmod 644 "$ROOTFS/etc/profile.d/eclipse-live.sh"

# ============================================================
# Deploy user dotfiles (niri desktop environment configs)
# ============================================================
echo "Installing Eclipse desktop configs..."

cp -a "$PROJECT_ROOT/config/skel/." "$ROOTFS/etc/skel/"

mkdir -p "$ROOTFS/root"
cp -a "$PROJECT_ROOT/config/skel/." "$ROOTFS/root/"
chmod 755 "$ROOTFS/root/.config/niri/autostart.sh"
chmod 755 "$ROOTFS/root/.config/ranger/scope.sh"

mkdir -p "$ROOTFS/usr/share/eclipse/wlogout/icons"
cp "$PROJECT_ROOT/config/skel/.config/wlogout/icons/"*.png \
    "$ROOTFS/usr/share/eclipse/wlogout/icons/"

# Set fish as the default shell in alacritty (root keeps /bin/sh for recovery)
# Fish is launched via alacritty's shell config: shell = { program = "/usr/bin/fish" }

# ============================================================
# Cleanup
# ============================================================
echo "Cleaning up chroot mounts..."
umount "$ROOTFS/proc" 2>/dev/null || true
umount "$ROOTFS/dev"  2>/dev/null || true
umount "$ROOTFS/sys"  2>/dev/null || true
trap - EXIT

rm -f "$ROOTFS/etc/resolv.conf"
rm -rf "$ROOTFS/var/cache/xbps"

# ============================================================
# Ensure GRUB i386-pc modules exist for the installer
# ============================================================
# Void's grub package may not include i386-pc modules. Bundle them
# from the build host so grub-install works during installation.
if [ ! -f "$ROOTFS/usr/lib/grub/i386-pc/normal.mod" ]; then
    echo "GRUB i386-pc modules not in rootfs, bundling from host..."
    for d in /usr/lib/grub/i386-pc /usr/share/grub/i386-pc; do
        if [ -d "$d" ] && [ -f "$d/normal.mod" ]; then
            mkdir -p "$ROOTFS/usr/lib/grub/i386-pc"
            cp "$d/"*.mod "$ROOTFS/usr/lib/grub/i386-pc/"
            cp "$d/"*.lst "$ROOTFS/usr/lib/grub/i386-pc/" 2>/dev/null || true
            cp "$d/"*.img "$ROOTFS/usr/lib/grub/i386-pc/" 2>/dev/null || true
            echo "  Copied from $d"
            break
        fi
    done
fi

# ============================================================
# Slim down rootfs for live ISO (~700 MB savings)
# ============================================================
echo "Slimming rootfs for live ISO..."

# Firmware: keep by default so KMS / niri work on real hardware. Set
# ECLIPSE_STRIP_FIRMWARE=1 for a smaller ISO (console-oriented / VM-only).
if [ "$ECLIPSE_STRIP_FIRMWARE" = "1" ]; then
    echo "  Removing firmware blobs (ECLIPSE_STRIP_FIRMWARE=1)..."
    rm -rf "$ROOTFS/usr/lib/firmware"
    mkdir -p "$ROOTFS/usr/lib/firmware"
else
    echo "  Keeping firmware (unset ECLIPSE_STRIP_FIRMWARE or set to 0 to keep; use =1 to strip)."
fi

# Remove non-English locales (53 MB)
echo "  Stripping locales..."
if [ -d "$ROOTFS/usr/share/locale" ]; then
    find "$ROOTFS/usr/share/locale" -mindepth 1 -maxdepth 1 \
        ! -name 'en*' ! -name 'C' ! -name 'POSIX' -exec rm -rf {} + 2>/dev/null || true
fi

# Remove man/info pages (22 MB)
echo "  Removing man/info pages..."
rm -rf "$ROOTFS/usr/share/man" "$ROOTFS/usr/share/info"

# Remove kernel headers and module build artifacts
rm -rf "$ROOTFS"/usr/src/kernel-headers-*
find "$ROOTFS/lib/modules" -name 'build' -type l -delete 2>/dev/null || true
find "$ROOTFS/lib/modules" -name 'source' -type l -delete 2>/dev/null || true

echo ""
echo "=== Rootfs Build Complete ==="
echo "  $ROOTFS ($(du -sh "$ROOTFS" | cut -f1))"
