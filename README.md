# Ubuntu Touch kernel for Samsung Galaxy S10e

Kernel adaptation for **Samsung Galaxy S10e SM-G970F / beyond0lte (Exynos 9820)**,
targeting Ubuntu Touch with the existing Android 12 / API 32 vendor stack and Halium.
Other Exynos 9820 devices have not been validated by this port.

Based on LineageOS `lineage-23.2`, commit
`a412cfaf86b980ce35cae96a35f678c8ea551575` (Linux 4.14.356-openela-rc1).
The original kernel documentation remains in [README](README).

## Port changes

- Initialize the SAR ramdisk offset so the boot-partition initramfs can start.
- Preserve the default return value for empty security-hook lists, fixing the
  AF_UNIX/SO_PASSSEC failure found during bring-up.
- Accept an unavailable Binder transaction security context when SELinux is
  disabled, while retaining other permission/allocation failures.
- Translate the Samsung Android 12 DECON ioctl layout without removing the
  newer LineageOS ABI, enabling the vendor HWC display path.
- Layer Ubuntu Touch requirements over the Halium and Droidian fragments.
  Select AppArmor as the default security module, enable SquashFS and retain
  EROFS for vendor/odm. Let Halium discover USERDATA by partition name.
- Build `dm-crypt.ko` for early LUKS unlock, and a patched v4l2loopback 0.12.7
  exposing `capture_clients` for the userspace camera bridge.

`build-2` booted Lomiri and loaded profiles with the adapted rootfs, but lacked
UNIX socket peer labels. The config check alone cannot verify the AppArmor ABI.
After installing a new kernel, check `systemctl is-active apparmor` and
`cat /sys/kernel/security/apparmor/features/dbus/mask`. Verify `LinuxSecurityLabel`
in `busctl call org.freedesktop.DBus /org/freedesktop/DBus org.freedesktop.DBus GetConnectionCredentials s com.ubports.biometryd.Service`.
Retest MediaHub, biometric settings, Wi-Fi and the Android container.

## UBports Halium 12 comparison

The [UBports S10 kernel](https://gitlab.com/ubports/porting/community-ports/android10/samsung-galaxy-s10/kernel-samsung-exynos9820/-/tree/halium-12.0)
at `b9b70b29c94c` shares ancestor `dadaa813fa93` with this tree. Its stock
`exynos9820-beyond0lte_defconfig` resolves to Linux 4.14.280 with SELinux as
default and AppArmor disabled. Keep the newer LineageOS base, AppArmor and
fscrypt v2 support. The S10e configuration incorporates the following:

- UBports Bluetooth RFCOMM TTY and BNEP filters (`4c94b4dd1e9a`), alongside
  the shared RFCOMM, HIDP and virtual HCI options.
- AppArmor UNIX socket and D-Bus mediation from the [UBports S10 patch](https://gitlab.com/ubports/porting/community-ports/android10/samsung-galaxy-s10/kernel-samsung-exynos9820/-/commit/0d5d7e67bc4089f0cc4921d79746609df94fd2da)
  together with the [peer-label lifetime fix](https://gitlab.com/ubports/porting/community-ports/android11/xiaomi-redmi-note-10s/kernel-xiaomi-mt6785/-/commit/6476676bb82cb432771af5360e31b959f307fbc3).
- User namespaces with LOD_SEC disabled, System V IPC, VT and the `system`
  partition argument. Both trees use Samsung's SAR boot partition `/dev/sda14`.
- The UBports screen-wake change (`ca6ddfc87701`) targets `Y771_D`; the S10e
  selects `Y771` in both configurations. Do not apply it to a different driver.
- UBports ignores the Binder transaction security context flag (`d91f6cdf69e7`).
  Retain this port's narrower fallback. Check `vndservicemanager` and HWC
  startup with AppArmor enabled on the phone.

## Encryption

Lomiri's Security & Privacy panel uses **fscrypt** for `/home/phablet`.
The LineageOS base includes v2 policies (`92d36e381429`). The build checks
fscrypt support for ext4 and F2FS. For the Halium ext4 userdata layout, verify
the filesystem's `encrypt` feature, the image's fscrypt/PAM setup and unlock
after reboot before advertising `FilesystemEncryption: true` in the device's
DeviceInfo configuration. The [settings plugin](https://gitlab.com/ubports/development/core/lomiri-system-settings/-/tree/main/plugins/security-privacy)
uses this flag to show the option. The retained `dm-crypt.ko` is separate:
mounting a previous LUKS volume requires explicit initramfs support.

## Build locally

The compiler, builder image and camera-module sources are pinned in
[ubuntu-touch/sources.lock.json](ubuntu-touch/sources.lock.json). Downloaded inputs are
verified with SHA-256. Gitiles regenerates toolchain archive timestamps, so
`toolchain-files.json` pins every file's contents, mode and symlink target while
allowing those timestamps to vary. The v4l2loopback archive is pinned as a whole.
Config fragments are included in this repository; the
upstream Halium/Droidian fragments come from `common_fragments` commit
`438e885f38dba4840677b5b4f8bf5166e21e2b32`.

On an x86-64 Linux machine with Docker:

```sh
builder=$(python3 -c 'import json; print(json.load(open("ubuntu-touch/sources.lock.json"))["builder_image"])')
docker run --rm -v "$PWD:/src" -w /src "$builder" bash -c \
  'git config --global --add safe.directory /src; ./ubuntu-touch/install-build-deps.sh && ./ubuntu-touch/build.sh'
```

Docker may create root-owned build files in the checkout. Build products stay in
`.build/`, downloaded archives in `.cache/`, and release files in `dist/`; all are
ignored by Git. `S10E_JOBS` controls parallelism. The same build script is used in
Actions; it does not access or flash a connected phone.

`SOURCE_DATE_EPOCH` and build identity come from the source commit. The kernel
release includes the commit ID so modules from different kernel commits are not
silently mixed. Rebuilding from a tag retains that same release string.

## Actions and Build releases

- A push or manual run on `main` builds and validates the bundle and publishes
  **Linux 4.14.356-beyond0lte-2 · Ubuntu Touch / Halium 12** (example).
  Tags continue the existing `build-N` sequence. `build-1` is Droidian only.
- Pull requests run the build and checks without release permissions.
- Release numbering uses existing Build tags/releases, independently of CI run
  numbers. Publishing is serialized. Rerunning the same source commit reuses its
  release or resumes its incomplete draft.
- The draft becomes a regular Latest release after all assets are uploaded.
  Hardware validation is tracked separately in `build-info.json`.
- Temporary CI artifacts expire after 14 days; releases are the distribution
  channel for retained bundles.

The default GitHub branch should be `main` so manual Actions runs are available.
The release job is restricted to this port's GitHub repository and `main`.

## Release contents and OS integration

| File | Purpose |
| --- | --- |
| `Image` | Uncompressed arm64 kernel |
| `dtbs.tar.gz` | Compiled DTB/DTBO files with their original relative paths |
| `modules.tar.gz` | Matching `/lib/modules/<kernel-release>/` tree, including dm-crypt and v4l2loopback |
| `kernel.config` | Resolved kernel configuration |
| `Module.symvers` | Symbol versions for additional modules |
| `sources.lock.json` | Pinned build inputs and provenance |
| `toolchain-files.json` | Exact toolchain file checksums and metadata |
| `build-info.json` | Source commit, compiler, kernel release and validation status |
| `SHA256SUMS` | Checksums of the files above |

This is **not a flashable boot image**. The Ubuntu Touch device port must select a
specific Build and checksum, construct a matching initramfs/`boot.img`, install
the module tree and run `depmod` for its kernel release. Optional LUKS unlock must use
the `dm-crypt.ko` from that same Build. Device-tree partition packaging is also an
OS-installation responsibility; raw DTBs are not Samsung partition images.

No stock proprietary vendor images, personal data, SSH keys or user credentials
are included. Userspace graphics/audio/camera fixes belong to the OS adaptation
repository, rather than this kernel bundle.

The Linux kernel and imported components retain their original licenses; see
[COPYING](COPYING) and the per-file notices. The release tag identifies the
corresponding kernel sources; v4l2loopback sources and its local patch are pinned
by the lock file and included patch.
