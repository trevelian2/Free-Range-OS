#!/bin/bash
# Makes the setup disc.  sudo installer/build.sh OS-IMAGE FINAL-NAME OUTPUT.iso
# OS-IMAGE is what goes on the disc; FINAL-NAME is where the PC gets updates from.
set -euxo pipefail
OS=$1 NAME=$2 OUT=$(realpath -m "$3")
cd "$(dirname "$(realpath "$0")")/.."
WORK=${WORK:-/var/tmp/freerange-disc}
rm -rf "$WORK"; mkdir -p "$WORK"/{store,run,iso/LiveOS,iso/images/pxeboot} "$(dirname "$OUT")"

# The OS itself, in the form the install tool reads straight from the disc
podman push -q "$OS" "containers-storage:[overlay@$WORK/store+$WORK/run]$NAME"
SIZE=$(du -s --block-size=1 "$WORK/store/overlay" | cut -f1)
podman build -t localhost/setup-disc --build-arg "OS=$OS" --build-arg "IMAGE=$NAME" --build-arg "SIZE=$SIZE" -f installer/Containerfile .

cat > "$WORK/grub.cfg" <<'G'
set timeout_style=hidden
set timeout=1
set default=0
insmod all_video
set gfxpayload=keep
search --no-floppy --set=root -l FREERANGE
set args="root=live:CDLABEL=FREERANGE rd.live.image rd.live.overlay.overlayfs=1 enforcing=0 quiet rhgb splash loglevel=3 systemd.show_status=false rd.systemd.show_status=false rd.udev.log_level=3 vt.global_cursor_default=0"
menuentry "Set up Free Range OS" { linux /images/pxeboot/vmlinuz $args
 initrd /images/pxeboot/initrd.img }
menuentry "Set up Free Range OS (basic graphics)" { linux /images/pxeboot/vmlinuz $args nomodeset
 initrd /images/pxeboot/initrd.img }
G
cat > "$WORK/make.sh" <<'M'
set -euxo pipefail
dnf -yq install squashfs-tools xorriso dosfstools mtools grub2-tools grub2-tools-extra grub2-pc-modules grub2-efi-x64-cdboot shim-x64 >/dev/null
cd /work
mksquashfs /rootfs iso/LiveOS/squashfs.img -noappend -no-progress -comp zstd -Xcompression-level $LEVEL -e sysroot/ostree
mksquashfs store iso/LiveOS/os.img -noappend -no-progress -comp zstd -Xcompression-level $LEVEL
cp /rootfs/usr/lib/modules/*/vmlinuz iso/images/pxeboot/vmlinuz
cp /rootfs/usr/lib/modules/*/initramfs.img iso/images/pxeboot/initrd.img
# Starting up on newer PCs (UEFI, works with Secure Boot)
mkdir -p iso/EFI/BOOT iso/EFI/fedora iso/boot/grub2
one() { find /boot /usr/lib/efi -name "$1" 2>/dev/null | head -1; }
cp "$(one shimx64.efi)" iso/EFI/BOOT/BOOTX64.EFI
cp "$(one mmx64.efi)" iso/EFI/BOOT/mmx64.efi
cp "$(one gcdx64.efi)" iso/EFI/BOOT/grubx64.efi
for d in EFI/BOOT EFI/fedora boot/grub2; do cp grub.cfg iso/$d/grub.cfg; done
truncate -s 30M efi.img; mkfs.fat -F16 -n FRSETUP efi.img; mcopy -i efi.img -s iso/EFI ::
# and on older ones (BIOS)
cp -r /usr/lib/grub/i386-pc iso/boot/grub2/
grub2-mkimage -O i386-pc-eltorito -d /usr/lib/grub/i386-pc -o iso/images/eltorito.img -p /boot/grub2 \
    iso9660 biosdisk normal configfile search search_label linux all_video gfxterm part_gpt part_msdos fat echo test
xorriso -as mkisofs -o /out/disc.iso -R -J -V FREERANGE -iso-level 3 \
    --grub2-mbr /usr/lib/grub/i386-pc/boot_hybrid.img -partition_offset 16 -appended_part_as_gpt \
    -append_partition 2 C12A7328-F81F-11D2-BA4B-00A0C93EC93B efi.img -iso_mbr_part_type EBD0A0A2-B9E5-4433-87C0-68B6B72699C7 \
    -c boot.cat --boot-catalog-hide -b images/eltorito.img -no-emul-boot -boot-load-size 4 -boot-info-table --grub2-boot-info \
    -eltorito-alt-boot -e '--interval:appended_partition_2:all::' -no-emul-boot iso
ls -lh iso/LiveOS iso/images/pxeboot /out
M
podman run --rm --privileged --security-opt label=disable -e "LEVEL=${LEVEL:-15}" --mount type=image,source=localhost/setup-disc,dst=/rootfs \
    -v "$WORK:/work" -v "$(dirname "$OUT"):/out" quay.io/fedora/fedora:latest bash /work/make.sh
mv "$(dirname "$OUT")/disc.iso" "$OUT" 2>/dev/null || true
umount "$WORK/store/overlay" 2>/dev/null || true
rm -rf "$WORK" || true
