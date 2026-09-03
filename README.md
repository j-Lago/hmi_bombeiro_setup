# HMI Bombeiro — Raspberry Pi Setup

Scripts para configuração inicial de um Raspberry Pi destinado à execução da HMI `bombeiro`.

O setup configura o sistema para executar a aplicação em **modo console**, utilizando **raylib 6.0 com backend DRM/KMS**, além de instalar as dependências necessárias e configurar a montagem automática de USB drives.

## Instalação rápida

A partir de uma instalação nova do Raspberry Pi OS, configure inicialmente o usuário:

```text
Username: bombeiro
Hostname: bombeiro
```

Em seguida, execute:

```bash
cd /tmp
git clone https://github.com/j-Lago/hmi_bombeiro_setup.git
cd hmi_bombeiro_setup
chmod +x system_initial_config.sh
sudo ./system_initial_config.sh
```

Ao final da execução, reinicie o Raspberry Pi:

```bash
sudo reboot
```
