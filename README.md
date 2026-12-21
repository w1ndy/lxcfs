# lxcfs

Minimal, production-ready **LXCFS 6.x** (`6.0.6` LTS) container image built from the official upstream release tarball with FUSE3, targeting Kubernetes on **Talos Linux** (`cgroup v2`, `linux/amd64`).

## Image

Published to GitHub Container Registry via GitHub Actions:

```text
ghcr.io/w1ndy/lxcfs:latest
ghcr.io/w1ndy/lxcfs:sha-<short-sha>
ghcr.io/w1ndy/lxcfs:<version>        # on v* tags
```

## Runtime Behavior

- **`LXCFS_MOUNT_POINT`**: Mount target inside the container (default: `/var/lib/lxcfs`).
- **Stale mount cleanup**: `entrypoint.sh` creates `$LXCFS_MOUNT_POINT` and lazily unmounts any stale FUSE mount (`fusermount3 -uz` / `umount -l`) before starting.
- **Signals & `preStop`**: `entrypoint.sh` uses `exec /usr/bin/lxcfs "$@" "$MOUNT_POINT"` so `SIGTERM`/`SIGINT` go directly to `lxcfs`. Pair with a Kubernetes `preStop` hook (`fusermount3 -uz /var/lib/lxcfs/mnt`) for clean unmounting on pod termination.
- **Flags**: Container `args` are passed directly to `lxcfs` (for example `-l` for loadavg virtualization and `--enable-cfs` for CPU quota virtualization).

## Deploying on Talos Linux

Apply the included DaemonSet manifest (creates the privileged `lxcfs` namespace, mounts `/var/lib/lxcfs` with `Bidirectional` mount propagation, mounts FUSE at `/var/lib/lxcfs/mnt`, mounts `/sys/fs/cgroup`, and uses `updateStrategy.type: OnDelete` to avoid breaking existing workload bind mounts):

```bash
kubectl apply -f deploy/daemonset.yaml
```

Verify that LXCFS is serving virtualized `/proc` files on each node:

```bash
kubectl -n lxcfs get pods -o wide
```

### Talos Linux Notes

1. **Subdirectory FUSE mount (`/var/lib/lxcfs/mnt`)**: Mounting FUSE directly on top of the `Bidirectional` bind-mount root (`/var/lib/lxcfs`) does not propagate to the host. Keeping the `hostPath` volume at `/var/lib/lxcfs` (`mountPropagation: Bidirectional`) while setting `LXCFS_MOUNT_POINT=/var/lib/lxcfs/mnt` ensures the FUSE mount propagates cleanly across all nodes.
2. **Omit `hostPath.type` on workload pods**: On Talos Linux, `kubelet` runs inside its own container mount namespace without `/var/lib/lxcfs` mounted. Workload `hostPath` volumes pointing to `/var/lib/lxcfs/mnt/proc/...` **must omit `type`** (do not set `type: File`), or kubelet will fail the `hostPath` type check before starting the container.

## JupyterHub `singleuser.storage` Example

To expose cgroup-scoped memory limits inside JupyterHub singleuser pods, mount `/var/lib/lxcfs/mnt/proc/meminfo` over `/proc/meminfo` (omitting `hostPath.type` for Talos Linux compatibility):

```yaml
singleuser:
  storage:
    extraVolumes:
      - name: lxcfs-proc-meminfo
        hostPath:
          path: /var/lib/lxcfs/mnt/proc/meminfo
    extraVolumeMounts:
      - name: lxcfs-proc-meminfo
        mountPath: /proc/meminfo
        readOnly: true
```

## Local Build

```bash
docker build --platform linux/amd64 -t lxcfs:local .
docker run --rm lxcfs:local --version
```
