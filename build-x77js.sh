#!/usr/bin/env bash
# ============================================================
#  X77 JS - gerador de ISO (base Debian 12 + Openbox)
#  Feito para notebooks fracos (4 GB de RAM ou menos)
#
#  Uso (em um Debian/Ubuntu com internet, ~15 GB livres):
#      chmod +x build-x77js.sh
#      ./build-x77js.sh
#  A ISO final aparece em ./x77js/x77js-amd64.hybrid.iso
#
#  Notebook MUITO antigo (32 bits)? Rode assim:
#      ARCH=i386 KERNEL=686 ./build-x77js.sh
# ============================================================
set -euo pipefail

NAME="X77 JS"
SLUG="x77js"
ARCH="${ARCH:-amd64}"
KERNEL="${KERNEL:-amd64}"

if [ "$(id -u)" -ne 0 ]; then
  echo "Rode com sudo:  sudo ./build-x77js.sh"; exit 1
fi

apt-get update
apt-get install -y live-build debootstrap squashfs-tools xorriso debian-archive-keyring ca-certificates

rm -rf "$SLUG" && mkdir "$SLUG" && cd "$SLUG"

lb config \
  --distribution bookworm \
  --architectures "$ARCH" \
  --linux-flavours "$KERNEL" \
  --archive-areas "main contrib non-free-firmware" \
  --apt-recommends false \
  --debian-installer live \
  --debian-installer-gui true \
  --iso-application "$NAME" \
  --iso-publisher "$NAME" \
  --iso-volume "X77JS" \
  --image-name "$SLUG" \
  --bootappend-live "boot=live components quiet splash username=x77 hostname=x77js locales=pt_BR.UTF-8 keyboard-layouts=br timezone=America/Sao_Paulo"

# ---------------- Pacotes ----------------
mkdir -p config/package-lists
cat > config/package-lists/x77js.list.chroot <<'EOF'
# Base grafica leve
xorg
xserver-xorg-input-libinput
x11-xserver-utils
openbox
obconf
tint2
lightdm
lightdm-gtk-greeter
pcmanfm
lxterminal
lxappearance
feh
# Rede, audio e energia
network-manager
network-manager-gnome
pulseaudio
pavucontrol
volumeicon-alsa
acpi
tlp
zram-tools
# Programas essenciais
firefox-esr
firefox-esr-l10n-pt-br
mousepad
evince
mpv
file-roller
gvfs
gvfs-backends
policykit-1-gnome
# Fontes e sistema
fonts-dejavu
fonts-liberation
sudo
user-setup
locales
keyboard-configuration
console-setup
tzdata
bash-completion
curl
wget
htop
# Firmware de Wi-Fi/placas comuns
firmware-linux-free
firmware-misc-nonfree
firmware-iwlwifi
firmware-realtek
firmware-atheros
firmware-brcm80211
EOF

# ---------------- Arquivos do sistema ----------------
SK=config/includes.chroot/etc/skel/.config
mkdir -p "$SK/openbox" "$SK/tint2" config/includes.chroot/etc/lightdm \
         config/includes.chroot/etc/sysctl.d config/includes.chroot/etc/default

# Programas que abrem junto com a sessao
cat > "$SK/openbox/autostart" <<'EOF'
xsetroot -solid "#0b1020" &
tint2 &
nm-applet &
volumeicon &
/usr/lib/policykit-1-gnome/polkit-gnome-authentication-agent-1 &
EOF

# Painel (barra inferior) simples e leve
cat > "$SK/tint2/tint2rc" <<'EOF'
panel_items = TSC
panel_position = bottom center horizontal
panel_size = 100% 32
panel_background_id = 1
taskbar_mode = single_desktop
task_text = 1
task_maximum_size = 180 32
systray_padding = 6 2 4
time1_format = %H:%M
time2_format = %d/%m/%Y
time1_font = sans 10
time2_font = sans 8
clock_font_color = #ffffff 100
rounded = 0
border_width = 0
background_color = #11182b 100
background_color_hover = #1d2a4a 100
background_color_pressed = #2a3c6b 100
task_font_color = #ffffff 100
EOF

# Tela de login com a cara do X77 JS
cat > config/includes.chroot/etc/lightdm/lightdm-gtk-greeter.conf <<'EOF'
[greeter]
background=#0b1020
theme-name=Adwaita-dark
font-name=Sans 11
clock-format=%H:%M
indicators=~host;~spacer;~clock;~spacer;~session;~power
EOF

# Ajustes de memoria
cat > config/includes.chroot/etc/sysctl.d/99-x77js.conf <<'EOF'
vm.swappiness=100
vm.vfs_cache_pressure=50
EOF

# zram: compacta a RAM e rende como se tivesse mais memoria
cat > config/includes.chroot/etc/default/zramswap <<'EOF'
ALGO=zstd
PERCENT=50
PRIORITY=100
EOF

# ---------------- Login automatico e senha conhecida (modo live) ----------------
mkdir -p config/includes.chroot/usr/local/sbin config/includes.chroot/etc/systemd/system

cat > config/includes.chroot/usr/local/sbin/x77js-live-setup.sh <<'SETUPEOF'
#!/bin/sh
# Roda so no modo live: define senha "live" e entra direto no desktop.
U=$(getent passwd 1000 | cut -d: -f1)
[ -z "$U" ] && exit 0
echo "$U:live" | chpasswd
echo "root:live" | chpasswd
groupadd -f nopasswdlogin
usermod -aG nopasswdlogin,sudo "$U" 2>/dev/null || true
mkdir -p /etc/lightdm/lightdm.conf.d
cat > /etc/lightdm/lightdm.conf.d/50-x77js-autologin.conf <<EOF
[Seat:*]
autologin-user=$U
autologin-user-timeout=0
autologin-session=openbox
user-session=openbox
EOF
exit 0
SETUPEOF
chmod +x config/includes.chroot/usr/local/sbin/x77js-live-setup.sh

cat > config/includes.chroot/etc/systemd/system/x77js-live-setup.service <<'SVCEOF'
[Unit]
Description=X77 JS - configuracao do usuario live
After=live-config.service
Before=display-manager.service lightdm.service
ConditionKernelCommandLine=boot=live

[Service]
Type=oneshot
ExecStart=/usr/local/sbin/x77js-live-setup.sh
RemainAfterExit=yes

[Install]
WantedBy=multi-user.target
SVCEOF

# ---------------- Identidade do sistema ----------------
mkdir -p config/hooks/normal
cat > config/hooks/normal/0100-x77js-identidade.hook.chroot <<'EOF'
#!/bin/sh
set -e

cat > /etc/os-release <<OSR
PRETTY_NAME="X77 JS"
NAME="X77 JS"
ID=x77js
ID_LIKE=debian
VERSION="1.0"
VERSION_ID="1.0"
HOME_URL="https://x77js.local"
OSR

echo "X77 JS 1.0 \n \l" > /etc/issue
echo "X77 JS 1.0" > /etc/issue.net
echo "Bem-vindo ao X77 JS" > /etc/motd

echo "x77js" > /etc/hostname

# Servicos desnecessarios para deixar o boot mais rapido
systemctl disable ModemManager.service 2>/dev/null || true
systemctl disable bluetooth.service 2>/dev/null || true
systemctl enable zramswap.service 2>/dev/null || true
systemctl enable tlp.service 2>/dev/null || true
systemctl enable lightdm.service 2>/dev/null || true
systemctl enable x77js-live-setup.service 2>/dev/null || true

# Firefox mais leve: sem telemetria e com cache menor
mkdir -p /usr/lib/firefox-esr/distribution
cat > /usr/lib/firefox-esr/distribution/policies.json <<POL
{
  "policies": {
    "DisableTelemetry": true,
    "DisableFirefoxStudies": true,
    "OverrideFirstRunPage": "",
    "Homepage": { "StartPage": "homepage" }
  }
}
POL
EOF
chmod +x config/hooks/normal/0100-x77js-identidade.hook.chroot

# ---------------- Construir ----------------
lb build

echo
echo "Pronto! ISO gerada em: $(pwd)/${SLUG}-${ARCH}.hybrid.iso"
echo "Grave em um pendrive com Balena Etcher ou Rufus (modo DD)."
