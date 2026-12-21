#!/usr/bin/env bash
set -euo pipefail

USERNAME="bombeiro"
RAYLIB_VERSION="6.2"
RAYLIB_DIR="/tmp/raylib-${RAYLIB_VERSION}"

log() {
    echo
    echo "============================================================"
    echo "$1"
    echo "============================================================"
}

if [[ "${EUID}" -ne 0 ]]; then
    echo "Erro: execute este script com sudo:"
    echo "  sudo ./system_initial_config.sh"
    exit 1
fi

if ! id "${USERNAME}" >/dev/null 2>&1; then
    echo "Erro: o usuário '${USERNAME}' não existe."
    echo "Crie/configure o usuário durante a instalação do Raspberry Pi OS."
    exit 1
fi

log "Atualizando o sistema"
apt update

log "Instalando dependências"
apt install -y \
    curl \
    git \
    cmake \
    build-essential \
    pkg-config \
    libudev-dev \
    libasound2-dev \
    libdrm-dev \
    libegl1-mesa-dev \
    libgles2-mesa-dev \
    libgbm-dev

log "Obtendo raylib ${RAYLIB_VERSION}"
rm -rf "${RAYLIB_DIR}"
git clone --branch "${RAYLIB_VERSION}" --depth 1 \
    https://github.com/raysan5/raylib.git \
    "${RAYLIB_DIR}"

cd "${RAYLIB_DIR}"

echo "Versão do raylib:"
git describe --tags

cd src

make clean

log "Compilando raylib ${RAYLIB_VERSION} em modo DRM"
make \
    PLATFORM=PLATFORM_DRM \
    RAYLIB_LIBTYPE=STATIC \
    RAYLIB_BUILD_MODE=RELEASE

log "Instalando raylib"
make install \
    PLATFORM=PLATFORM_DRM \
    RAYLIB_LIBTYPE=STATIC \
    RAYLIB_BUILD_MODE=RELEASE

echo
echo "Raylib instalado:"
ls -lh /usr/local/lib/libraylib.a
ls -lh /usr/local/include/raylib.h

log "Instalando Rust para ${USERNAME}"

if [[ ! -x "/home/${USERNAME}/.cargo/bin/rustc" ]]; then
    sudo -u "${USERNAME}" -H bash -c \
        'curl --proto '"'"'=https'"'"' --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y'
else
    echo "Rust já está instalado para ${USERNAME}; mantendo instalação existente."
fi

echo
echo "Versões do Rust:"
sudo -u "${USERNAME}" -H bash -c \
    'source "$HOME/.cargo/env" && rustc --version && cargo --version && rustup show'

log "Configurando diretório de saída da HMI"

mkdir -p /var/lib/hmi/output
chown "${USERNAME}:${USERNAME}" /var/lib/hmi/output

mkdir -p /var/lib/hmi/settings
chown "${USERNAME}:${USERNAME}" /var/lib/hmi/settings

log "Configurando montagem automática de USB"

cat > /etc/systemd/system/usb-mount@.service <<EOF
[Unit]
Description=Mount USB device %i
After=dev-%i.device
BindsTo=dev-%i.device

[Service]
Type=oneshot
RemainAfterExit=yes

ExecStart=/bin/mkdir -p /media/usb-%i
ExecStart=/bin/mount -o uid=$(id -u "${USERNAME}"),gid=$(id -g "${USERNAME}") /dev/%i /media/usb-%i

ExecStop=/bin/umount /media/usb-%i
ExecStopPost=/bin/rmdir /media/usb-%i
EOF

cat > /etc/udev/rules.d/99-usb.rules <<'EOF'
ACTION=="add", KERNEL=="sd[a-z][0-9]", ENV{DEVTYPE}=="partition", RUN+="/usr/bin/systemctl start --no-block usb-mount@%k.service"
EOF

systemctl daemon-reload
udevadm control --reload-rules


log "Configurando splash estático do Plymouth"

SPLASH_URL="https://raw.githubusercontent.com/j-Lago/hmi_bombeiro_setup/main/splash.png"
PLYMOUTH_DIR="/usr/share/plymouth/themes/bombeiro"
CMDLINE_FILE="/boot/firmware/cmdline.txt"
CONFIG_FILE="/boot/firmware/config.txt"

apt install -y plymouth plymouth-themes

mkdir -p "${PLYMOUTH_DIR}"
curl -fL --retry 3 "${SPLASH_URL}" -o "${PLYMOUTH_DIR}/splash.png"

cat > "${PLYMOUTH_DIR}/bombeiro.plymouth" <<EOF
[Plymouth Theme]
Name=Bombeiro
Description=Imagem estática de inicialização
ModuleName=script

[script]
ImageDir=${PLYMOUTH_DIR}
ScriptFile=${PLYMOUTH_DIR}/bombeiro.script
EOF

cat > "${PLYMOUTH_DIR}/bombeiro.script" <<'EOF'
Window.SetBackgroundTopColor(0, 0, 0);
Window.SetBackgroundBottomColor(0, 0, 0);

splash_image = Image("splash.png");
splash_sprite = Sprite(splash_image);

splash_sprite.SetPosition(
    Window.GetX() + Window.GetWidth() / 2 - splash_image.GetWidth() / 2,
    Window.GetY() + Window.GetHeight() / 2 - splash_image.GetHeight() / 2,
    0
);
EOF

plymouth-set-default-theme bombeiro

# Acrescenta os parâmetros apenas se ainda não estiverem presentes.
for arg in quiet splash logo.nologo vt.global_cursor_default=0; do
    if ! grep -qw -- "${arg}" "${CMDLINE_FILE}"; then
        sed -i "1s/$/ ${arg}/" "${CMDLINE_FILE}"
    fi
done

# O arquivo atual termina com [all]. Acrescenta a opção sem substituir outras linhas.
if ! grep -qE '^[[:space:]]*disable_splash=1([[:space:]]*)$' "${CONFIG_FILE}"; then
    printf '\n[all]\ndisable_splash=1\n' >> "${CONFIG_FILE}"
fi

update-initramfs -u

log "Configurando boot em console"

systemctl set-default multi-user.target

# Criar autologin no tty1 para o usuário bombeiro.
mkdir -p /etc/systemd/system/getty@tty1.service.d

cat > /etc/systemd/system/getty@tty1.service.d/autologin.conf <<EOF
[Service]
ExecStart=
ExecStart=-/sbin/agetty --autologin ${USERNAME} --noclear %I \$TERM
EOF

systemctl daemon-reload

log "Configuração concluída"

echo
echo "Resumo:"
echo "  Usuário:              ${USERNAME}"
echo "  raylib:               ${RAYLIB_VERSION}"
echo "  raylib backend:       DRM"
echo "  raylib library:       /usr/local/lib/libraylib.a"
echo "  raylib header:        /usr/local/include/raylib.h"
echo "  HMI output:           /var/lib/hmi/output"
echo "  USB mount:            /media/usb-<device>"
echo "  Boot target:          multi-user.target"
echo "  Console autologin:    tty1 -> ${USERNAME}"
echo
echo "Reinicie o Raspberry Pi para aplicar a configuração de boot:"
echo
echo "  sudo reboot"
echo
