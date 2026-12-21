# HMI Bombeiro — Raspberry Pi Setup

Scripts para configuração inicial de um Raspberry Pi destinado à execução da HMI `bombeiro`.

O setup configura o sistema para executar a aplicação em **modo console**, utilizando **raylib 6.2 com backend DRM/KMS**, além de instalar as dependências necessárias e configurar a montagem automática de USB drives.

## Instalação rápida

Utilize o **Raspberry Pi Imager** e instale o sistema operacional **Raspberry Pi OS Lite de 64 bits**. 
Nas configuração, utilize:

```text
Username: bombeiro
Hostname: bombeiro
Password: bombeiro
```

Também configure sua rede WiFi com SSID e senha, de forma a tornar o dispositivo acessível via SSH em sua rede local.


Após o boot inicial, acesse o Raspberry Pi via SSH:

```bash
ssh bombeiro@bombeiro
```

Caso o Raspberry Pi tenha sido reinstalado ou suas chaves SSH tenham sido regeneradas, o cliente SSH poderá detectar uma alteração na chave de identificação do host (host key) e impedir a conexão, exibindo o aviso REMOTE HOST IDENTIFICATION HAS CHANGED!.

Se a alteração for esperada, remova o registro da chave antiga do arquivo known_hosts:

```bash
ssh-keygen -R bombeiro
```

Instale o GIT:
```bash
sudo apt update
sudo apt install -y git
```

Em seguida, execute:

```bash
cd /tmp
git clone https://github.com/j-Lago/hmi_bombeiro_setup.git
cd hmi_bombeiro_setup
chmod +x system_initial_config.sh
sudo ./system_initial_config.sh
```

Essa instalação inicial pode demorar vários minutos.
Ao final da execução, reinicie o Raspberry Pi:

```bash
sudo reboot
```
