#!/bin/bash
set -Eeuo pipefail

COMPAT="/home/nxt/compat/legacy"
WORK="/tmp/nxt-legacy-libs-v2"
STAMP="$(date +%Y%m%d-%H%M%S)"
BACKUP="/root/nxt-legacy-backup-$STAMP"

PHP="/home/nxt/bin/php/bin/php"
FPM="/home/nxt/bin/php/sbin/php-fpm"

echo "===== 1. PREPARANDO ====="
mkdir -p "$BACKUP" "$COMPAT" "$WORK"
cp -a /etc/ld.so.conf.d/nxt-legacy.conf "$BACKUP/" 2>/dev/null || true
cp -a /home/nxt/init.sh "$BACKUP/" 2>/dev/null || true
rm -f "$WORK"/*.deb

download_deb() {
    NAME="$1"
    shift

    echo
    echo "Descargando: $NAME"

    for URL in "$@"; do
        echo "Probando: $URL"

        if curl -fL --connect-timeout 15 --retry 2 \
            -o "$WORK/$NAME.deb" "$URL"; then

            if dpkg-deb --info "$WORK/$NAME.deb" >/dev/null 2>&1; then
                echo "OK: $NAME"
                return 0
            fi
        fi

        rm -f "$WORK/$NAME.deb"
    done

    echo "ERROR: no se pudo descargar $NAME"
    exit 1
}

echo "===== 2. DESCARGANDO PAQUETES LEGACY ====="

download_deb libreadline7 \
  "https://old-releases.ubuntu.com/ubuntu/pool/main/r/readline/libreadline7_7.0-5_amd64.deb" \
  "http://archive.ubuntu.com/ubuntu/pool/main/r/readline/libreadline7_7.0-3_amd64.deb"

download_deb libtinfo5 \
  "https://security.ubuntu.com/ubuntu/pool/universe/n/ncurses/libtinfo5_6.3-2ubuntu0.2_amd64.deb" \
  "http://archive.ubuntu.com/ubuntu/pool/universe/n/ncurses/libtinfo5_6.2-0ubuntu2_amd64.deb"

download_deb libssl11 \
  "https://archive.ubuntu.com/ubuntu/pool/main/o/openssl/libssl1.1_1.1.1f-1ubuntu2.24_amd64.deb" \
  "http://archive.ubuntu.com/ubuntu/pool/main/o/openssl/libssl1.1_1.1.1f-1ubuntu2_amd64.deb"

download_deb libonig4 \
  "https://old-releases.ubuntu.com/ubuntu/pool/universe/libo/libonig/libonig4_6.7.0-1_amd64.deb" \
  "http://archive.ubuntu.com/ubuntu/pool/universe/libo/libonig/libonig4_6.7.0-1_amd64.deb"

echo
echo "===== 3. PAQUETES DESCARGADOS ====="
ls -lh "$WORK"/*.deb

echo
echo "===== 4. EXTRAYENDO EN CARPETA PRIVADA ====="
rm -rf "$COMPAT"
mkdir -p "$COMPAT"

for DEB in "$WORK"/*.deb; do
    echo "Extrayendo: $(basename "$DEB")"
    dpkg-deb -x "$DEB" "$COMPAT"
done

echo
echo "===== 5. LOCALIZANDO BIBLIOTECAS ====="
find "$COMPAT" -type f -o -type l |
grep -E 'libreadline\.so\.7|libtinfo\.so\.5|libssl\.so\.1\.1|libcrypto\.so\.1\.1|libonig\.so\.4' |
sort

LIBDIRS="$(
    find "$COMPAT" \( -type f -o -type l \) \
      \( -name 'libreadline.so.7*' \
      -o -name 'libtinfo.so.5*' \
      -o -name 'libssl.so.1.1*' \
      -o -name 'libcrypto.so.1.1*' \
      -o -name 'libonig.so.4*' \) \
      -printf '%h\n' | sort -u
)"

if [ -z "$LIBDIRS" ]; then
    echo "ERROR: no se localizaron las bibliotecas extraídas"
    exit 1
fi

echo
echo "===== 6. REGISTRANDO RUTAS ====="
printf '%s\n' "$LIBDIRS" >/etc/ld.so.conf.d/nxt-legacy.conf
cat /etc/ld.so.conf.d/nxt-legacy.conf
ldconfig

echo
echo "===== 7. VERIFICANDO PHP ====="
echo "--- PHP CLI ---"
ldd "$PHP" | grep -E 'not found|readline|tinfo|ssl|crypto|onig' || true

echo
echo "--- PHP-FPM ---"
ldd "$FPM" | grep -E 'not found|readline|tinfo|ssl|crypto|onig' || true

MISSING="$(
    {
        ldd "$PHP"
        ldd "$FPM"
    } 2>&1 | grep 'not found' || true
)"

if [ -n "$MISSING" ]; then
    echo
    echo "ERROR: todavía faltan bibliotecas:"
    echo "$MISSING"
    exit 2
fi

echo
echo "===== 8. PROBANDO BINARIOS ====="
"$PHP" -v
"$FPM" -v

echo
echo "===== 9. REINICIANDO NXT ====="
bash /home/nxt/init.sh
sleep 8

echo
echo "===== 10. PROCESOS ====="
pgrep -af '/home/nxt/bin/php|php-fpm|/home/nxt/bin/nginx' | head -100 || true

echo
echo "===== 11. PUERTOS ====="
ss -lntp | grep -E ':80|:443|:8585' || true

echo
echo "===== 12. PRUEBAS WEB ====="
curl -sS -o /dev/null -w 'HTTP 80: %{http_code}\n' \
  --max-time 10 http://127.0.0.1/ || true

curl -sS -o /dev/null -w 'HTTP 8585: %{http_code}\n' \
  --max-time 10 http://127.0.0.1:8585/ || true

curl -ksS -o /dev/null -w 'HTTPS 443: %{http_code}\n' \
  --max-time 10 https://127.0.0.1/ || true

echo
echo "===== REPARACION COMPLETADA ====="
