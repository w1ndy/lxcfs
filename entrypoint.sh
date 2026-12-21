#!/bin/sh
set -eu

case "${1:-}" in
  -v|--version|-h|--help)
    exec /usr/bin/lxcfs "$@"
    ;;
esac

MOUNT_POINT="${LXCFS_MOUNT_POINT:-/var/lib/lxcfs}"

mkdir -p "$MOUNT_POINT"

# Clean up any stale FUSE mount left behind by an unclean previous exit.
fusermount3 -uz "$MOUNT_POINT" 2>/dev/null || umount -l "$MOUNT_POINT" 2>/dev/null || true

# Exec directly into lxcfs so SIGTERM/SIGINT are delivered to lxcfs.
# In Kubernetes, pair this with a preStop hook that runs fusermount3 -uz.
exec /usr/bin/lxcfs "$@" "$MOUNT_POINT"
