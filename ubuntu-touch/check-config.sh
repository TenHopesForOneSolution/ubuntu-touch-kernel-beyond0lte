#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-2.0-only
set -euo pipefail
config=${1:?Expected resolved kernel configuration}
require() {
    grep -Fqx "$1" "$config" || { echo "Missing: $1" >&2; exit 1; }
}
for setting in FHANDLE VT VT_CONSOLE DEVTMPFS DEVTMPFS_MOUNT USER_NS EROFS_FS \
    PID_NS NET_NS IPC_NS UTS_NS CGROUPS ANDROID_BINDER_IPC MODULES BLK_DEV_DM \
    SECURITYFS SECURITY_APPARMOR DEFAULT_SECURITY_APPARMOR BLK_DEV_LOOP OVERLAY_FS \
    SQUASHFS SQUASHFS_XZ KEYS FS_ENCRYPTION EXT4_FS_ENCRYPTION F2FS_FS_ENCRYPTION \
    CRYPTO_AES CRYPTO_XTS CRYPTO_CTS CMDLINE_EXTEND; do
    require "CONFIG_${setting}=y"
done
require 'CONFIG_DEFAULT_SECURITY="apparmor"'
require 'CONFIG_DM_CRYPT=m'
require '# CONFIG_FRAMEBUFFER_CONSOLE is not set'
