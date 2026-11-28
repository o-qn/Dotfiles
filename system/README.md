# Optional system settings

System-level templates (not deployed by `install.py`; on CachyOS/Arch, `scripts/setup-cachyos.sh` installs them automatically):

- **`greetd/` & `noctalia-greeter/`**: Login greeter templates. Verify the `user` account in `greetd/config.toml` matches your distro (`greeter` on Arch/CachyOS, `greetd` on Fedora, `_greetd` on Debian/Ubuntu) and back up `/etc/greetd/config.toml` and `/var/lib/noctalia-greeter/` before replacing them. `sync.toml` is an initial fallback replaced by desktop appearance sync.
- **`lact/config.yaml`**: RTX 3080 Ti undervolt VF curve, +800 memory clock offset, 365W power cap, and custom fan curve for `/etc/lact/config.yaml` (`lactd.service`).
- **`sysctl/99-network-tuning.conf`**: Persistent `fq` qdisc + `bbr` congestion control + `tcp_fastopen = 3` for `/etc/sysctl.d/`.
- **`snapper/root-timeline.conf`**: Hourly Snapper retention policy (applied by `scripts/setup-snapper.sh`).
- **`udev/70-noctalia-bongocat.rules`**: Apex 7 TKL input permissions for Bongo Cat (applied by `scripts/setup-noctalia-plugins.sh`).
- **`timezone`**: Default system timezone (`Asia/Amman`).

```bash
sudo timedatectl set-timezone Asia/Amman
sudo noctalia-greeter passwordless-sync enable "$USER"
```

Change the desktop wallpaper to trigger greeter sync. Apply service changes at your next boot.
