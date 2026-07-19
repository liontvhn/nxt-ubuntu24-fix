# NXT Ubuntu 24 Fix

Script de compatibilidad para ejecutar el PHP incluido en NXT sobre Ubuntu 24.04 amd64.

Corrige estas dependencias heredadas:

- libreadline.so.7
- libssl.so.1.1
- libcrypto.so.1.1
- libonig.so.4
- libtinfo5

Las bibliotecas se extraen de forma privada dentro de:

`/home/nxt/compat/legacy`

No reemplaza OpenSSL 3 ni las bibliotecas modernas de Ubuntu.

## Uso

`chmod +x repair-legacy-php-ubuntu24.sh`

`sudo bash repair-legacy-php-ubuntu24.sh`

## Requisitos

- Ubuntu 24.04
- Arquitectura amd64
- NXT instalado en `/home/nxt`
- Acceso root
- Conexion a Internet
