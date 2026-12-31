.PHONY: all dynamod dynamod-fetch installer rootfs iso clean distclean test-qemu test-qemu-serial test-qemu-install test-qemu-disk test-qemu-disk-serial test-qemu-smoke

ECLIPSE_VERSION ?= $(shell cat $(CURDIR)/VERSION)
VOID_DATE       ?=
VOID_SHA256     ?=
ECLIPSE_ALLOW_SHELL_INSTALLER ?=
ECLIPSE_STRIP_FIRMWARE ?=
BUILD_DIR       := $(CURDIR)/build
ROOTFS_DIR      := $(BUILD_DIR)/rootfs
ISO_FILE        := $(BUILD_DIR)/eclipse-linux-$(ECLIPSE_VERSION).iso


DYNAMOD_DIR     := $(CURDIR)/dynamod
DYNAMOD_REF     ?= $(shell cat $(CURDIR)/.dynamod-rev)
DYNAMOD_ZIG_OUT := $(DYNAMOD_DIR)/zig/zig-out/bin
DYNAMOD_RUST_OUT := $(shell if [ -d "$(DYNAMOD_DIR)/rust/target/x86_64-unknown-linux-musl/release" ]; then \
	echo "$(DYNAMOD_DIR)/rust/target/x86_64-unknown-linux-musl/release"; else \
	echo "$(DYNAMOD_DIR)/rust/target/release"; fi)

all: iso

# Fetch the pinned dynamod revision. Existing checkout: fetch and reset to the pin.
dynamod-fetch:
	@if [ -d "$(DYNAMOD_DIR)/.git" ]; then \
		git -C "$(DYNAMOD_DIR)" fetch --depth 1 origin "$(DYNAMOD_REF)" && \
		git -C "$(DYNAMOD_DIR)" checkout --detach "$(DYNAMOD_REF)"; \
	else \
		git init -q "$(DYNAMOD_DIR)" && \
		git -C "$(DYNAMOD_DIR)" remote add origin https://github.com/sinisterMage/dynamod.git && \
		git -C "$(DYNAMOD_DIR)" fetch --depth 1 origin "$(DYNAMOD_REF)" && \
		git -C "$(DYNAMOD_DIR)" checkout --detach FETCH_HEAD; \
	fi
	@test "$$(git -C "$(DYNAMOD_DIR)" rev-parse HEAD)" = "$(DYNAMOD_REF)"

# dynamod builds as the current user (needs zig + rustup configured for your user).
# Do NOT run this target under sudo.
dynamod:
	@if [ ! -d "$(DYNAMOD_DIR)/.git" ]; then \
		echo "ERROR: $(DYNAMOD_DIR) is not a git checkout. Run 'make dynamod-fetch'."; exit 1; \
	fi
	@actual=$$(git -C "$(DYNAMOD_DIR)" rev-parse HEAD); \
	if [ "$$actual" != "$(DYNAMOD_REF)" ]; then \
		echo "ERROR: dynamod is at $$actual, expected pinned $(DYNAMOD_REF)."; \
		echo "  Run 'make dynamod-fetch' to check out the pinned revision."; exit 1; \
	fi
	@echo "dynamod revision: $(DYNAMOD_REF)"
	cd "$(DYNAMOD_DIR)" && neomake run all

# GUI installer — builds as the current user.
# Requires: rustup target add x86_64-unknown-linux-musl && sudo pacman -S musl
# Do NOT run this target under sudo.
INSTALLER_DIR   := $(CURDIR)/eclipse-installer
INSTALLER_BIN   := $(INSTALLER_DIR)/target/x86_64-unknown-linux-musl/release/eclipse-installer

installer:
	cargo build --manifest-path $(INSTALLER_DIR)/Cargo.toml \
		--target x86_64-unknown-linux-musl --release --locked

# rootfs and iso require root for chroot/mount/losetup.
# They invoke sudo internally so the top-level `make` can run unprivileged.
# rootfs depends on installer so a clean tree cannot silently ship the old shell installer.
rootfs: dynamod installer
	sudo env ECLIPSE_VERSION="$(ECLIPSE_VERSION)" \
		VOID_DATE="$(VOID_DATE)" \
		VOID_SHA256="$(VOID_SHA256)" \
		ECLIPSE_STRIP_FIRMWARE="$(ECLIPSE_STRIP_FIRMWARE)" \
		ECLIPSE_ALLOW_SHELL_INSTALLER="$(ECLIPSE_ALLOW_SHELL_INSTALLER)" \
		scripts/build-rootfs.sh $(BUILD_DIR)

iso: rootfs
	sudo env ECLIPSE_VERSION="$(ECLIPSE_VERSION)" \
		scripts/build-iso.sh $(BUILD_DIR)

test-qemu:
	@[ -f $(ISO_FILE) ] || { echo "ERROR: $(ISO_FILE) not found. Run 'make iso' first."; exit 1; }
	@echo "Booting Eclipse Linux ISO in QEMU..."
	@QEMU_EXTRA=""; \
	if [ -w /dev/kvm ]; then \
		QEMU_EXTRA="-enable-kvm -cpu host"; \
		echo "KVM: enabled"; \
	else \
		echo "KVM: not available (will be slower)"; \
	fi; \
	qemu-system-x86_64 \
		$$QEMU_EXTRA \
		-cdrom $(ISO_FILE) \
		-boot d \
		-m 2048M \
		-smp 2 \
		-device virtio-vga-gl \
		-display gtk,gl=on

test-qemu-serial:
	@[ -f $(ISO_FILE) ] || { echo "ERROR: $(ISO_FILE) not found. Run 'make iso' first."; exit 1; }
	@echo "Booting Eclipse Linux ISO in QEMU (serial console)..."
	@QEMU_EXTRA=""; \
	if [ -w /dev/kvm ]; then \
		QEMU_EXTRA="-enable-kvm -cpu host"; \
		echo "KVM: enabled"; \
	else \
		echo "KVM: not available (will be slower)"; \
	fi; \
	qemu-system-x86_64 \
		$$QEMU_EXTRA \
		-cdrom $(ISO_FILE) \
		-boot d \
		-m 2048M \
		-smp 2 \
		-nographic \
		-no-reboot

# Bounded, headless smoke test: boots the ISO, logs in on the serial console,
# runs `dynamodctl tree`, and fails on timeout or missing services.
test-qemu-smoke:
	@[ -f $(ISO_FILE) ] || { echo "ERROR: $(ISO_FILE) not found. Run 'make iso' first."; exit 1; }
	@scripts/test-qemu-smoke.sh "$(ISO_FILE)"

test-qemu-install:
	@[ -f $(ISO_FILE) ] || { echo "ERROR: $(ISO_FILE) not found. Run 'make iso' first."; exit 1; }
	@echo "Booting Eclipse Linux ISO in QEMU with a blank 20GB disk for installation..."
	@mkdir -p $(BUILD_DIR)
	@[ -f $(BUILD_DIR)/test-disk.qcow2 ] || qemu-img create -f qcow2 $(BUILD_DIR)/test-disk.qcow2 20G
	@QEMU_EXTRA=""; \
	if [ -w /dev/kvm ]; then \
		QEMU_EXTRA="-enable-kvm -cpu host"; \
		echo "KVM: enabled"; \
	else \
		echo "KVM: not available (will be slower)"; \
	fi; \
	qemu-system-x86_64 \
		$$QEMU_EXTRA \
		-cdrom $(ISO_FILE) \
		-drive file=$(BUILD_DIR)/test-disk.qcow2,format=qcow2,if=virtio \
		-boot d \
		-m 2048M \
		-smp 2 \
		-device virtio-vga-gl \
		-display gtk,gl=on

test-qemu-disk:
	@[ -f $(BUILD_DIR)/test-disk.qcow2 ] || { echo "ERROR: $(BUILD_DIR)/test-disk.qcow2 not found. Run 'make test-qemu-install' and install first."; exit 1; }
	@echo "Booting from installed disk..."
	@QEMU_EXTRA=""; \
	if [ -w /dev/kvm ]; then \
		QEMU_EXTRA="-enable-kvm -cpu host"; \
		echo "KVM: enabled"; \
	else \
		echo "KVM: not available (will be slower)"; \
	fi; \
	qemu-system-x86_64 \
		$$QEMU_EXTRA \
		-drive file=$(BUILD_DIR)/test-disk.qcow2,format=qcow2,if=virtio \
		-m 2048M \
		-smp 2 \
		-device virtio-vga-gl \
		-display gtk,gl=on

test-qemu-disk-serial:
	@[ -f $(BUILD_DIR)/test-disk.qcow2 ] || { echo "ERROR: $(BUILD_DIR)/test-disk.qcow2 not found. Run 'make test-qemu-install' and install first."; exit 1; }
	@echo "Booting from installed disk (serial console)..."
	@echo "Tip: select 'Eclipse Linux (serial console)' from the GRUB menu."
	@QEMU_EXTRA=""; \
	if [ -w /dev/kvm ]; then \
		QEMU_EXTRA="-enable-kvm -cpu host"; \
		echo "KVM: enabled"; \
	else \
		echo "KVM: not available (will be slower)"; \
	fi; \
	qemu-system-x86_64 \
		$$QEMU_EXTRA \
		-drive file=$(BUILD_DIR)/test-disk.qcow2,format=qcow2,if=virtio \
		-m 2048M \
		-smp 2 \
		-nographic \
		-no-reboot

clean:
	rm -rf $(BUILD_DIR)

distclean: clean
	cd $(DYNAMOD_DIR) && neomake run clean
