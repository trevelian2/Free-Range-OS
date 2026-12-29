#!/bin/bash
# Prepares the setup disc's own small system.
set -ouex pipefail
chmod 755 /usr/libexec/freerange-{installer,install}
rm -rf /etc/yum.repos.d/*

# Sign in as nobody in particular, and show only our window
useradd -m setup
echo 'setup ALL=(root) NOPASSWD: /usr/libexec/freerange-install, /usr/bin/systemctl reboot, /usr/bin/systemctl poweroff' > /etc/sudoers.d/setup
chmod 440 /etc/sudoers.d/setup
systemctl enable freerange-installer.service
systemctl set-default graphical.target
rm -f /etc/systemd/system/autovt@.service
systemctl mask getty@.service kmsconvt@.service autovt@.service systemd-firstboot.service bootc-fetch-apply-updates.timer \
    bootloader-update.service systemd-oomd.service sshd.service rpm-ostree-countme.timer || true
mkdir -p /etc/systemd/logind.conf.d /usr/lib/containers/storage /run/freerange-os
printf '[Login]\nNAutoVTs=0\nReserveVT=0\nHandleLidSwitch=ignore\nIdleAction=ignore\n' > /etc/systemd/logind.conf.d/10-setup.conf

# Room for work files: the disc itself can't be written to
rm -rf /var/tmp /var/lib/containers; mkdir -p /var/tmp /var/lib/containers
systemctl enable var-tmp.mount var-lib-containers.mount 'usr-lib-containers-storage.mount'

# The same startup as the finished OS
if [[ -f /usr/share/plymouth/plymouthd.defaults ]]; then sed -i 's/^Theme=.*/Theme=freerange/' /usr/share/plymouth/plymouthd.defaults; fi
plymouth-set-default-theme freerange
sed -i -e 's/^NAME=.*/NAME="Free Range OS Setup"/' -e 's/^PRETTY_NAME=.*/PRETTY_NAME="Free Range OS Setup"/' /usr/lib/os-release
KERNEL=$(ls /usr/lib/modules | head -1)
DRACUT_NO_XATTR=1 dracut --force --zstd --no-hostonly --reproducible --add "plymouth dmsquash-live" \
    --omit-drivers "nouveau amdgpu radeon i915 xe" \
    "/usr/lib/modules/$KERNEL/initramfs.img" "$KERNEL"
