# 07-plymouth.sh — Limpia la consola al apagar/reiniciar (antes de 10-sv-stop.sh).
if [ -L /var/service/lightdm ]; then
    sv stop lightdm >/dev/null 2>&1 || true
fi
printf '\033[2J\033[H' > /dev/tty1 2>/dev/null || true
