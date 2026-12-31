use std::fmt;

use zeroize::Zeroize;

pub const BACKTITLE: &str = "Eclipse Linux";
pub const LOG_PATH: &str = "/tmp/eclipse-install.log";
pub const TARGET_MNT: &str = "/mnt/eclipse-target";
pub const DEFAULT_HOSTNAME: &str = "eclipse";
pub const EFI_LABEL: &str = "ECLIPSE_EFI";
pub const ROOT_LABEL: &str = "eclipse-root";
pub const GRUB_BIOS_MODULES: &str =
    "part_gpt part_msdos ext2 btrfs xfs fat normal configfile linux search echo test all_video";
pub const USER_GROUPS: &str = "wheel,audio,video,input,_seatd";
pub const USER_SHELL: &str = "/usr/bin/fish";
pub const SQUASHFS_CANDIDATES: &[&str] = &["/run/dynamod/live/squash", "/run/rootfsbase", "/"];
pub const RSYNC_EXCLUDES: &[&str] = &["/run/*", "/tmp/*", "/proc/*", "/sys/*", "/dev/*"];

pub const TIMEZONE_REGIONS: &[&str] = &[
    "Africa",
    "America",
    "Antarctica",
    "Arctic",
    "Asia",
    "Atlantic",
    "Australia",
    "Europe",
    "Indian",
    "Pacific",
    "US",
];

/// Profile script that auto-starts the niri Wayland session on tty1.
/// Replaces greetd which has session-worker hangs in seatd/dynamod environments.
pub const NIRI_AUTOSTART_PROFILE: &str = r#"# Auto-start Eclipse niri session on tty1 after login
if [ "$(tty)" = "/dev/tty1" ] && [ -z "$WAYLAND_DISPLAY" ]; then
    exec /usr/bin/eclipse-niri-session
fi
"#;

/// Busybox symlinks created inside the initramfs staging directory.
pub const BUSYBOX_SYMLINKS: &[&str] = &["sh", "mount", "umount", "losetup", "blkid", "switch_root"];

/// Shared library name prefixes copied into the initramfs for kmod.
pub const INITRAMFS_LIB_PATTERNS: &[&str] = &["libzstd", "liblzma", "libcrypto", "libz"];

/// Return the partition device path for a disk and partition number.
///
/// Linux block-device names that end in a digit use a `p` separator
/// (`/dev/nvme0n1` -> `/dev/nvme0n1p1`, `/dev/mmcblk0` -> `/dev/mmcblk0p1`,
/// `/dev/loop0`, `/dev/md0`, `/dev/dm-0`). Names ending in a letter do not
/// (`/dev/sda` -> `/dev/sda1`, `/dev/vda` -> `/dev/vda1`).
pub fn partition_path_for(disk: &str, num: u8) -> String {
    let trimmed = disk.trim_end_matches('/');
    let ends_in_digit = trimmed
        .as_bytes()
        .last()
        .map(|b| b.is_ascii_digit())
        .unwrap_or(false);
    if ends_in_digit {
        format!("{}p{}", trimmed, num)
    } else {
        format!("{}{}", trimmed, num)
    }
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum FsType {
    Ext4,
    Btrfs,
    Xfs,
}

impl FsType {
    pub fn as_str(&self) -> &'static str {
        match self {
            FsType::Ext4 => "ext4",
            FsType::Btrfs => "btrfs",
            FsType::Xfs => "xfs",
        }
    }

    pub fn description(&self) -> &'static str {
        match self {
            FsType::Ext4 => "ext4 (recommended, stable)",
            FsType::Btrfs => "Btrfs (snapshots, compression)",
            FsType::Xfs => "XFS (high performance)",
        }
    }

    pub const ALL: &[FsType] = &[FsType::Ext4, FsType::Btrfs, FsType::Xfs];
}

impl fmt::Display for FsType {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        f.write_str(self.as_str())
    }
}

/// Information about a detected block device.
#[derive(Debug, Clone)]
pub struct DiskInfo {
    pub path: String,
    pub size_gb: u64,
    pub model: String,
}

impl fmt::Display for DiskInfo {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        write!(f, "{} - {}GB - {}", self.path, self.size_gb, self.model)
    }
}

/// All values collected by the wizard, passed to the installation thread.
#[derive(Clone)]
pub struct InstallConfig {
    pub disk: String,
    pub disk_info: String,
    pub uefi: bool,
    pub fs_type: FsType,
    pub hostname: String,
    pub root_password: Option<String>,
    pub username: String,
    pub user_password: Option<String>,
    pub timezone: String,
    pub squashfs_mount: String,
}

impl fmt::Debug for InstallConfig {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        f.debug_struct("InstallConfig")
            .field("disk", &self.disk)
            .field("disk_info", &self.disk_info)
            .field("uefi", &self.uefi)
            .field("fs_type", &self.fs_type)
            .field("hostname", &self.hostname)
            .field(
                "root_password",
                &self.root_password.as_ref().map(|_| "<redacted>"),
            )
            .field("username", &self.username)
            .field(
                "user_password",
                &self.user_password.as_ref().map(|_| "<redacted>"),
            )
            .field("timezone", &self.timezone)
            .field("squashfs_mount", &self.squashfs_mount)
            .finish()
    }
}

impl Drop for InstallConfig {
    fn drop(&mut self) {
        if let Some(pass) = self.root_password.as_mut() {
            pass.zeroize();
        }
        if let Some(pass) = self.user_password.as_mut() {
            pass.zeroize();
        }
    }
}

impl InstallConfig {
    pub fn new(squashfs_mount: String) -> Self {
        Self {
            disk: String::new(),
            disk_info: String::new(),
            uefi: std::path::Path::new("/sys/firmware/efi").is_dir(),
            fs_type: FsType::Ext4,
            hostname: DEFAULT_HOSTNAME.to_string(),
            root_password: None,
            username: String::new(),
            user_password: None,
            timezone: "UTC".to_string(),
            squashfs_mount,
        }
    }

    /// Returns the partition device path for the given partition number.
    pub fn partition_path(&self, num: u8) -> String {
        partition_path_for(&self.disk, num)
    }

    pub fn efi_partition(&self) -> Option<String> {
        if self.uefi {
            Some(self.partition_path(1))
        } else {
            None
        }
    }

    pub fn root_partition(&self) -> String {
        self.partition_path(2)
    }

    pub fn boot_mode_str(&self) -> &'static str {
        if self.uefi {
            "UEFI"
        } else {
            "BIOS (Legacy)"
        }
    }

    /// Accounts that would have no password on the installed system.
    pub fn passwordless_accounts(&self) -> Vec<&str> {
        let mut accounts = Vec::new();
        if self.root_password.is_none() {
            accounts.push("root");
        }
        if self.user_password.is_none() && !self.username.is_empty() {
            accounts.push(self.username.as_str());
        }
        accounts
    }

    pub fn has_passwordless_accounts(&self) -> bool {
        self.root_password.is_none() || self.user_password.is_none()
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn partition_path_uses_p_for_digit_suffix_devices() {
        assert_eq!(partition_path_for("/dev/nvme0n1", 1), "/dev/nvme0n1p1");
        assert_eq!(partition_path_for("/dev/nvme0n1", 2), "/dev/nvme0n1p2");
        assert_eq!(partition_path_for("/dev/mmcblk0", 1), "/dev/mmcblk0p1");
        assert_eq!(partition_path_for("/dev/loop0", 2), "/dev/loop0p2");
        assert_eq!(partition_path_for("/dev/md0", 2), "/dev/md0p2");
        assert_eq!(partition_path_for("/dev/dm-0", 2), "/dev/dm-0p2");
    }

    #[test]
    fn partition_path_has_no_p_for_letter_suffix_devices() {
        assert_eq!(partition_path_for("/dev/sda", 1), "/dev/sda1");
        assert_eq!(partition_path_for("/dev/sda", 2), "/dev/sda2");
        assert_eq!(partition_path_for("/dev/vda", 2), "/dev/vda2");
        assert_eq!(partition_path_for("/dev/nvme0n1/", 1), "/dev/nvme0n1p1");
    }

    #[test]
    fn passwordless_accounts_are_reported() {
        let mut config = InstallConfig::new("/run/dynamod/live/squash".to_string());
        config.username = "alice".to_string();
        assert_eq!(config.passwordless_accounts(), vec!["root", "alice"]);

        config.root_password = Some("root-secret".to_string());
        assert_eq!(config.passwordless_accounts(), vec!["alice"]);
        assert!(config.has_passwordless_accounts());

        config.user_password = Some("user-secret".to_string());
        assert!(config.passwordless_accounts().is_empty());
        assert!(!config.has_passwordless_accounts());
    }

    #[test]
    fn debug_redacts_password_material() {
        let mut config = InstallConfig::new("/run/dynamod/live/squash".to_string());
        config.root_password = Some("root-secret-value".to_string());
        config.user_password = Some("user-secret-value".to_string());
        let rendered = format!("{:?}", config);
        assert!(!rendered.contains("root-secret-value"));
        assert!(!rendered.contains("user-secret-value"));
        assert!(rendered.contains("<redacted>"));
    }
}
