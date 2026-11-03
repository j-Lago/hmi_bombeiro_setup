```bash
#!/usr/bin/env bash
set -euo pipefail

USERNAME="bombeiro"
RAYLIB_VERSION="6.0"
RAYLIB_DIR="/tmp/raylib-${RAYLIB_VERSION}"

log() {
    echo
    echo "============================================================"
    echo "$1"
    echo "============================================================"
}

# Verificar se o script está sendo executado como root.
if [[ "$(id -u)" -ne 0 ]]; then
    echo "Erro: execute este script com sudo:"
    echo "  sudo ./system_initial_config.sh"
    exit 1
fi

# Verificar se o usuário da HMI existe.
if ! id "${USERNAME}" >/dev/null 2>&1; then
    echo "Erro: o usuário '${USERNAME}' não existe."
    echo "Crie/configure o usuário durante a instalação do Raspberry Pi OS."
    exit 1
fi

# Obter UID e GID reais do usuário da HMI.
USB_UID=$(id -u "${USERNAME}")
USB_GID=$(id -g "${USERNAME}")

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

log "Configurando montagem automática de USB"

# Serviço responsável pela montagem de cada partição USB.
# As opções UID/GID permitem escrita pelo usuário bombeiro.
cat > /etc/systemd/system/usb-mount@.service <<EOF
[Unit]
Description=Mount USB device %i
After=dev-%i.device
BindsTo=dev-%i.device

[Service]
Type=oneshot
RemainAfterExit=yes

ExecStartPre=/bin/mkdir -p /media/usb-%i
ExecStart=/bin/mount -o rw,nosuid,nodev,noexec,uid=${USB_UID},gid=${USB_GID},fmask=0133,dmask=0022 /dev/%i /media/usb-%i

ExecStop=/bin/umount /media/usb-%i
ExecStopPost=-/bin/rmdir /media/usb-%i
EOF

# Regra udev: iniciar o serviço quando uma partição USB for conectada.
cat > /etc/udev/rules.d/99-usb.rules <<'EOF'
ACTION=="add", KERNEL=="sd[a-z][0-9]", ENV{DEVTYPE}=="partition", RUN+="/usr/bin/systemctl start --no-block usb-mount@%k.service"
EOF

systemctl daemon-reload
udevadm control --reload-rules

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
echo "  UID:                  ${USB_UID}"
echo "  GID:                  ${USB_GID}"
echo "  raylib:               ${RAYLIB_VERSION}"
echo "  raylib backend:       DRM"
echo "  raylib library:       /usr/local/lib/libraylib.a"
echo "  raylib header:        /usr/local/include/raylib.h"
echo "  HMI output:           /var/lib/hmi/output"
echo "  USB mount:            /media/usb-<device>"
echo "  USB owner:            ${USERNAME}"
echo "  USB permissions:      files 644, directories 755"
echo "  USB access:           read/write"
echo "  Boot target:          multi-user.target"
echo "  Console autologin:    tty1 -> ${USERNAME}"
echo
echo "Reinicie o Raspberry Pi para aplicar a configuração de boot:"
echo
echo "  sudo reboot"
echo
```
