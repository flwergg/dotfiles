
#!/bin/bash
# gaby's dotfiles installer

set -e

DOTFILES_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BACKUP_DIR="$HOME/.dotfiles-backup-$(date +%s)"

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
PINK='\033[0;35m'
NC='\033[0m'

log()     { echo -e "${BLUE}  →${NC} $1"; }
success() { echo -e "${GREEN}  ✓${NC} $1"; }
warn()    { echo -e "${YELLOW}  !${NC} $1"; }
error()   { echo -e "${RED}  ✗${NC} $1"; exit 1; }
section() { echo -e "\n${PINK}── $1 ${NC}"; }

echo -e "${PINK}"
echo "  ╭──────────────────────────────╮"
echo "  │     gaby's dotfiles          │"
echo "  │     arch + sway              │"
echo "  ╰──────────────────────────────╯"
echo -e "${NC}"

# Checks
[ "$EUID" -eq 0 ] && error "don't run this as root"
[[ ! -f /etc/arch-release ]] && error "this is for arch btw"

for cmd in sudo git; do
    command -v "$cmd" &>/dev/null || error "$cmd is required"
done

# AUR helper
section "Checking AUR helper"

if ! command -v yay &>/dev/null; then
    warn "yay not found, installing..."
    sudo pacman -S --needed --noconfirm git base-devel

    if [ ! -d /tmp/yay/.git ]; then
        git clone https://aur.archlinux.org/yay.git /tmp/yay
    fi

    (cd /tmp/yay && makepkg -si --noconfirm)
    success "yay installed"
else
    success "yay found"
fi

# Packages
section "Installing packages"

PACMAN_PACKAGES=(
    # Core Sway
    xdg-desktop-portal-wlr
    xdg-desktop-portal-gtk
    hyprpicker
    python
    python-pip
    python-pipx
    python-i3ipc

    # Audio
    pipewire
    pipewire-alsa
    pipewire-jack
    pipewire-pulse
    wireplumber
    gst-plugin-pipewire
    pavucontrol
    playerctl
    mpd
    mpc
    cava

    # Wayland utils
    grim
    slurp
    swappy
    wl-clipboard
    cliphist
    wlsunset
    awww

    # Network & Bluetooth
    networkmanager
    network-manager-applet
    blueman
    bluez
    bluez-utils

    # Terminal & shell
    kitty
    zsh
    zsh-autosuggestions
    zsh-syntax-highlighting
    zsh-history-substring-search

    # Notifications
    swaync

    # Quickshell
    quickshell

    # Theming
    python-pywal
    qt5ct
    qt6ct
    qt6-5compat
    kvantum
    papirus-icon-theme
    nwg-look
    polkit-gnome

    # Fonts
    ttf-jetbrains-mono-nerd
    noto-fonts
    noto-fonts-emoji

    # System utils
    brightnessctl
    acpi
    upower
    fastfetch
    btop
    bat
    lsd
    zoxide
    jq
    curl
    git

    # Apps
    nemo
    mpv
    gpu-screen-recorder
)

AUR_PACKAGES=(
    swayfx
    swaylock-effects
    mpd-mpris
)

FAILED_PACKAGES=()

log "Installing pacman packages..."

for pkg in "${PACMAN_PACKAGES[@]}"; do
    if sudo pacman -S --needed --noconfirm "$pkg"; then
        success "$pkg"
    else
        warn "Failed to install $pkg"
        FAILED_PACKAGES+=("$pkg")
    fi
done

log "Installing AUR packages..."

for pkg in "${AUR_PACKAGES[@]}"; do
    if yay -S --needed --noconfirm "$pkg"; then
        success "$pkg"
    else
        warn "Failed to install $pkg"
        FAILED_PACKAGES+=("$pkg")
    fi
done

# Python tools
section "Installing Python tools"

if command -v pipx &>/dev/null; then
    pipx ensurepath

    if pipx install autotiling; then
        success "autotiling installed"
    else
        warn "autotiling installation failed"
    fi
else
    warn "pipx unavailable; skipping autotiling"
fi

# Services
section "Enabling services"

if sudo systemctl enable --now NetworkManager; then
    success "NetworkManager"
else
    warn "Could not enable NetworkManager"
fi

if sudo systemctl enable --now bluetooth; then
    success "bluetooth"
else
    warn "Could not enable bluetooth"
fi

# Directories
section "Creating directories"

DIRS=(
    "$HOME/Pictures/Fonditos"
    "$HOME/Pictures/Screenshots"
    "$HOME/.local/bin"
    "$HOME/.local/share"
    "$HOME/.config"
)

for dir in "${DIRS[@]}"; do
    mkdir -p "$dir"
    success "$dir"
done

# Backup and copy configs
section "Copying dotfiles"

mkdir -p "$BACKUP_DIR"
log "Backup directory: $BACKUP_DIR"

copy_config() {
    local src="$DOTFILES_DIR/.config/$1"
    local dst="$HOME/.config/$1"

    if [ -e "$src" ]; then
        mkdir -p "$(dirname "$dst")"

        if [ -e "$dst" ]; then
            mkdir -p "$BACKUP_DIR/$(dirname "$1")"
            mv "$dst" "$BACKUP_DIR/$1"
        fi

        cp -r "$src" "$dst"
        success "$1"
    else
        warn "$1 not found, skipping"
    fi
}

copy_config "sway"
copy_config "kitty"
copy_config "quickshell"
copy_config "swaync"
copy_config "cava"
copy_config "fastfetch"
copy_config "btop"
copy_config "mpv"
copy_config "wal"
copy_config "scripts"

if [ -f "$DOTFILES_DIR/.zshrc" ]; then
    [ -f "$HOME/.zshrc" ] && mv "$HOME/.zshrc" "$BACKUP_DIR/.zshrc"
    cp "$DOTFILES_DIR/.zshrc" "$HOME/.zshrc"
    success ".zshrc"
fi

# Script permissions
section "Setting script permissions"

if [ -d "$HOME/.config/scripts" ]; then
    find "$HOME/.config/scripts" -type f -name '*.sh' -exec chmod +x {} +
    success "scripts are executable"
else
    warn "scripts folder not found"
fi

# Quickshell launcher
section "Creating Quickshell launcher"

cat > "$HOME/.local/bin/start-quickshell.sh" <<'EOF'
#!/bin/bash

pkill quickshell 2>/dev/null || true
sleep 1
nohup quickshell > "$HOME/.local/share/quickshell.log" 2>&1 &
EOF

chmod +x "$HOME/.local/bin/start-quickshell.sh"
success "Quickshell launcher created"

# Check essentials
section "Checking desktop essentials"

for cmd in kitty quickshell sway; do
    if command -v "$cmd" &>/dev/null; then
        success "$cmd available"
    else
        warn "$cmd is not available in PATH"
    fi
done

# Wallpapers
section "Wallpapers"

if [ -d "$DOTFILES_DIR/Wallpapers" ] && \
   [ -n "$(ls -A "$DOTFILES_DIR/Wallpapers" 2>/dev/null)" ]; then
    cp -r "$DOTFILES_DIR/Wallpapers/." "$HOME/Pictures/Fonditos/"
    success "wallpapers copied"
else
    warn "no wallpapers in repo — add them manually"
fi

# Default shell
section "Setting zsh as default shell"

ZSH_PATH="$(command -v zsh || true)"

if [ -n "$ZSH_PATH" ]; then
    if [ "$SHELL" != "$ZSH_PATH" ]; then
        if chsh -s "$ZSH_PATH"; then
            success "default shell set to zsh"
        else
            warn "chsh failed — change shell manually"
        fi
    else
        success "zsh is already default shell"
    fi
else
    warn "zsh not found"
fi

# Summary
echo -e "\n${PINK}── Done! ─────────────────────────────${NC}"
echo ""

if [ "${#FAILED_PACKAGES[@]}" -gt 0 ]; then
    warn "Some packages failed:"
    printf '  - %s\n' "${FAILED_PACKAGES[@]}"
else
    success "All packages installed"
fi

echo ""
echo "Things to do manually:"
echo -e "  ${YELLOW}·${NC} Add your gif to ~/.config/quickshell/assets/gifs/ (rename to current.gif)"
echo -e "  ${YELLOW}·${NC} Set up Plymouth and SDDM"
echo -e "  ${YELLOW}·${NC} Install Catppuccin GTK + cursor themes"
echo -e "  ${YELLOW}·${NC} Log out and back in for zsh to take effect"
echo ""
echo -e "  ${GREEN}enjoy your setup! ✨${NC}"
echo ""
