#!/usr/bin/env bash
set -euo pipefail

# Bootstrap this Umbriel + Noctalia desktop on a fresh CachyOS (or Arch) install.
# Safe to re-run; all package installs use --needed and existing /etc configs are backed up.

INSTALL_GAMING=1
INSTALL_FLATPAK=1
CONFIGURE_SYSTEM=1

usage() {
    cat <<'EOF'
Usage: setup-cachyos.sh [options]

Options:
  --no-gaming    Skip cachyos-gaming-meta, mangohud, gamescope, gamemode
  --no-flatpak   Skip Flatpak apps (Qalculate!, Flatseal) and GTK overrides
  --no-system    Skip /etc configs (greetd, noctalia-greeter, LACT, sysctl, timezone, fish shell)
  -h, --help     Show this help message
EOF
}

while (( $# > 0 )); do
    case "$1" in
        --no-gaming)  INSTALL_GAMING=0 ;;
        --no-flatpak) INSTALL_FLATPAK=0 ;;
        --no-system)  CONFIGURE_SYSTEM=0 ;;
        -h|--help)    usage; exit 0 ;;
        *)
            printf 'Unknown option: %s\n' "$1" >&2
            usage >&2
            exit 2
            ;;
    esac
    shift
done

if (( EUID == 0 )); then
    printf 'Run as your desktop user (without sudo); privileged steps invoke sudo.\n' >&2
    exit 1
fi

if ! command -v pacman >/dev/null 2>&1; then
    printf 'This script targets CachyOS / Arch Linux (pacman not found).\n' >&2
    exit 1
fi

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
REPO_DIR="$(cd -- "$SCRIPT_DIR/.." && pwd)"

if [[ "$USER" != "qn" ]]; then
    printf 'Note: tracked symlink configs reference /home/qn. Use copy mode (`python3 install.py`) if your username is %s.\n' "$USER"
fi

log() {
    printf '\n==> %s\n' "$*"
}

repo_has() {
    pacman -Si "$1" >/dev/null 2>&1
}

# Pick the first package name available in sync repos.
pick_repo_pkg() {
    local candidate
    for candidate in "$@"; do
        if repo_has "$candidate"; then
            printf '%s' "$candidate"
            return 0
        fi
    done
    return 1
}

sudo -v

# Ensure an AUR helper (CachyOS ships paru in its repos).
AUR_HELPER=""
if command -v paru >/dev/null 2>&1; then
    AUR_HELPER="paru"
elif command -v yay >/dev/null 2>&1; then
    AUR_HELPER="yay"
elif repo_has paru; then
    log "Installing paru from CachyOS/Arch repos"
    sudo pacman -S --needed paru
    AUR_HELPER="paru"
else
    printf 'No AUR helper found (paru or yay). Install paru first, then re-run this script.\n' >&2
    exit 1
fi

log "Syncing official & CachyOS repo packages"
PACMAN_PKGS=(
    base-devel
    git
    curl
    wget
    jq
    polkit
    pipewire
    pipewire-pulse
    wireplumber
    greetd
    xdg-desktop-portal
    xdg-desktop-portal-gtk
    xdg-utils
    xdg-user-dirs
    wl-clipboard
    libnotify
    qt6-wayland
    kitty
    fish
    fastfetch
    btop
    neovim
    zed
    loupe
    ark
    easyeffects
    mpv
    lact
    qt6ct
    flatpak
    gvfs
    gvfs-smb
    ffmpegthumbnailer
    unrar
    unzip
    eza
    fzf
    fd
    bat
    ripgrep
    zoxide
    python
    uv
    nodejs
    npm
    ddcutil
    evtest
    socat
    iproute2
    pacman-contrib
    noto-fonts
    noto-fonts-emoji
    ttf-firacode-nerd
    ttf-fantasque-nerd
    papirus-icon-theme
)

if pkg="$(pick_repo_pkg 7zip p7zip)"; then
    PACMAN_PKGS+=("$pkg")
fi

# Prefer official repo stable packages when present; fall back to AUR -git below.
AUR_PKGS=(
    bibata-cursor-theme-bin
    zen-browser-bin
    mpvpaper
    pwvucontrol
    bitwarden-cli
)

if repo_has umbriel; then
    PACMAN_PKGS+=(umbriel)
else
    AUR_PKGS+=(umbriel-git)
fi

if repo_has xdg-desktop-portal-umbriel; then
    PACMAN_PKGS+=(xdg-desktop-portal-umbriel)
fi

if repo_has luciole; then
    PACMAN_PKGS+=(luciole)
else
    AUR_PKGS+=(luciole-git)
fi

if repo_has noctalia; then
    PACMAN_PKGS+=(noctalia)
else
    AUR_PKGS+=(noctalia-git)
fi

if repo_has noctalia-greeter; then
    PACMAN_PKGS+=(noctalia-greeter)
else
    AUR_PKGS+=(noctalia-greeter-git)
fi

if (( INSTALL_GAMING )); then
    if repo_has cachyos-gaming-meta; then
        PACMAN_PKGS+=(cachyos-gaming-meta)
    fi
    PACMAN_PKGS+=(mangohud gamescope gamemode)
fi

sudo pacman -S --needed "${PACMAN_PKGS[@]}"

log "Installing AUR packages via $AUR_HELPER"
"$AUR_HELPER" -S --needed "${AUR_PKGS[@]}"

# Install Umbriel's portal backend separately only if umbriel-git did not bundle it.
if [[ ! -x /usr/lib/xdg-desktop-portal-umbriel && ! -x /usr/libexec/xdg-desktop-portal-umbriel ]]; then
    for portal_pkg in xdg-desktop-portal-umbriel-git xdg-desktop-portal-umbriel; do
        if "$AUR_HELPER" -Si "$portal_pkg" >/dev/null 2>&1; then
            log "Installing $portal_pkg"
            "$AUR_HELPER" -S --needed "$portal_pkg"
            break
        fi
    done
fi

if (( INSTALL_FLATPAK )); then
    log "Installing user Flatpaks and applying GTK theme overrides"
    flatpak remote-add --user --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo
    flatpak install --user -y --or-update flathub \
        io.github.Qalculate \
        com.github.tchx84.Flatseal
    flatpak override --user \
        --filesystem=xdg-config/gtk-3.0:ro \
        --filesystem=xdg-config/gtk-4.0:ro
fi

if (( CONFIGURE_SYSTEM )); then
    stamp="$(date +%Y%m%d-%H%M%S)"

    if (( INSTALL_GAMING )) && getent group gamemode >/dev/null 2>&1 && ! id -nG "$USER" | grep -qw gamemode; then
        log "Adding $USER to the gamemode group for CPU governor and sysctl privileges"
        sudo usermod -aG gamemode "$USER"
    fi

    if [[ -f "$REPO_DIR/system/sysctl/99-network-tuning.conf" ]]; then
        log "Installing BBR + fq sysctl tuning"
        sudo install -Dm644 "$REPO_DIR/system/sysctl/99-network-tuning.conf" /etc/sysctl.d/99-network-tuning.conf
        sudo sysctl --system >/dev/null
    fi

    if [[ -f "$REPO_DIR/system/lact/config.yaml" ]]; then
        log "Installing LACT GPU profile (RTX 3080 Ti curve) and enabling lactd"
        if sudo test -f /etc/lact/config.yaml && ! sudo cmp -s "$REPO_DIR/system/lact/config.yaml" /etc/lact/config.yaml; then
            sudo cp -a /etc/lact/config.yaml "/etc/lact/config.yaml.bak-$stamp"
        fi
        sudo install -Dm644 "$REPO_DIR/system/lact/config.yaml" /etc/lact/config.yaml
        sudo systemctl enable --now lactd.service
    fi

    if [[ -f "$REPO_DIR/system/timezone" ]]; then
        tz="$(tr -d '[:space:]' < "$REPO_DIR/system/timezone")"
        if [[ -n "$tz" ]]; then
            log "Setting system timezone to $tz"
            sudo timedatectl set-timezone "$tz"
        fi
    fi

    log "Configuring greetd + noctalia-greeter"
    greeter_user=""
    for candidate in greeter greetd _greetd; do
        if id -u "$candidate" >/dev/null 2>&1; then
            greeter_user="$candidate"
            break
        fi
    done

    if [[ -n "$greeter_user" ]]; then
        if sudo test -f /etc/greetd/config.toml; then
            sudo cp -a /etc/greetd/config.toml "/etc/greetd/config.toml.bak-$stamp"
        fi
        sudo install -d -m755 /etc/greetd
        sudo tee /etc/greetd/config.toml >/dev/null <<EOF
[terminal]
vt = 1

[default_session]
command = "/usr/bin/noctalia-greeter-session"
user = "$greeter_user"
EOF
        if [[ -f "$REPO_DIR/system/noctalia-greeter/greeter.toml" ]]; then
            tmp_greeter="$(mktemp)"
            sed -E "s|^default = \".*\"|default = \"$USER\"|" "$REPO_DIR/system/noctalia-greeter/greeter.toml" > "$tmp_greeter"
            sudo install -Dm644 "$tmp_greeter" /etc/noctalia-greeter/greeter.toml
            rm -f "$tmp_greeter"
        fi
        if [[ -f "$REPO_DIR/system/noctalia-greeter/sync.toml" ]] && ! sudo test -f /var/lib/noctalia-greeter/sync.toml; then
            sudo install -Dm644 "$REPO_DIR/system/noctalia-greeter/sync.toml" /var/lib/noctalia-greeter/sync.toml
            sudo chown -R "$greeter_user:$greeter_user" /var/lib/noctalia-greeter
        fi
        if command -v noctalia-greeter >/dev/null 2>&1; then
            sudo noctalia-greeter passwordless-sync enable "$USER" || true
        fi
        for dm in sddm gdm lightdm ly plasma-login-manager; do
            if systemctl is-enabled "${dm}.service" >/dev/null 2>&1; then
                sudo systemctl disable "${dm}.service"
            fi
        done
        sudo systemctl enable greetd.service
    else
        printf 'Warning: could not find greetd user account (greeter/greetd/_greetd); skipped /etc/greetd/config.toml.\n' >&2
    fi

    fish_path="$(command -v fish || true)"
    current_shell="$(getent passwd "$USER" | cut -d: -f7)"
    if [[ -n "$fish_path" && "$current_shell" != "$fish_path" ]]; then
        log "Setting default login shell to $fish_path"
        chsh -s "$fish_path"
    fi
fi

if command -v xdg-user-dirs-update >/dev/null 2>&1; then
    xdg-user-dirs-update
fi
mkdir -p "$HOME/Pictures/Screenshots" "$HOME/.local/share/wallpapers/videos"

cat <<EOF

Bootstrap complete! Next steps:

  1. Deploy dotfiles:
       cd "$REPO_DIR"
       python3 install.py --check
       python3 install.py --symlink

  2. Reboot into greetd / noctalia-greeter and select the Umbriel session.

  3. Inside your Umbriel session, finish theming, plugins, and hardware setup:
       bash "$REPO_DIR/scripts/apply-theme.sh"
       noctalia msg plugins update official
       for p in noctalia/bitwarden noctalia/bongocat noctalia/mpvpaper noctalia/wallhaven noctalia/notes noctalia/timer; do
           noctalia msg plugins enable "\$p" || true
       done
       bash "$REPO_DIR/scripts/setup-ocr.sh"
       bash "$REPO_DIR/scripts/setup-brightness.sh"
       bash "$REPO_DIR/scripts/setup-noctalia-plugins.sh"
       bash "$REPO_DIR/scripts/setup-snapper.sh"
EOF
