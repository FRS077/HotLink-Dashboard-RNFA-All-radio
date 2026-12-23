#!/bin/bash
#
#   HotLink Dashboard RNFA All-Radio — installation des scripts du Dashboard sur le HotLink
#   Copyright (C) 2026 - 2027 FRS077 Romuald — groupe RNFA — rnfa.fr — contact.amc62@orange.fr
#
#   À lancer une fois en root, depuis le dossier du Dashboard :
#       sudo bash /var/www/html/install.sh
#
#   Installe, à partir des fichiers déjà présents dans /var/www/html :
#     - /usr/local/bin/update-dash.sh   (bouton « Mise à jour » du Dashboard)
#     - /usr/local/bin/hotlink-fixperms (remise automatique des droits du site)
#     - les autorisations sudo de www-data pour ces deux scripts
#   puis rend le site à www-data. Le système est remis en lecture seule à la fin.
#   Ne modifie ni la configuration SVXLink, ni config.php, ni le mot de passe.
#
#   This program is free software; you can redistribute it and/or modify
#   it under the terms of the GNU General Public License as published by
#   the Free Software Foundation; either version 2 of the License, or
#   (at your option) any later version.
#
#   This program is distributed in the hope that it will be useful,
#   but WITHOUT ANY WARRANTY; without even the implied warranty of
#   MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
#   GNU General Public License for more details.

WEB_DIR=/var/www/html

if [ "$(id -u)" -ne 0 ]; then
    echo "Erreur : à lancer en root (sudo bash $WEB_DIR/install.sh)"
    exit 1
fi
if [ ! -f "$WEB_DIR/assets/update-dash.sh" ]; then
    echo "Erreur : $WEB_DIR/assets/update-dash.sh introuvable"
    exit 1
fi

echo "=== HotLink Dashboard RNFA All-Radio : installation des scripts ==="

WAS_RO=0
if findmnt -no OPTIONS / 2>/dev/null | tr ',' '\n' | grep -qx 'ro'; then
    WAS_RO=1
    mount -o remount,rw / || { echo "Erreur : impossible de passer le système en écriture"; exit 1; }
fi

mkdir -p /usr/local/bin

# 1. Script de mise à jour (bouton « Mise à jour »)
if bash -n "$WEB_DIR/assets/update-dash.sh" \
   && cp "$WEB_DIR/assets/update-dash.sh" /usr/local/bin/update-dash.sh \
   && chmod 755 /usr/local/bin/update-dash.sh; then
    echo "OK  /usr/local/bin/update-dash.sh"
else
    echo "ERREUR  /usr/local/bin/update-dash.sh"
fi

# 2. Script de remise des droits
if [ -f "$WEB_DIR/assets/hotlink-fixperms" ] \
   && cp "$WEB_DIR/assets/hotlink-fixperms" /usr/local/bin/hotlink-fixperms \
   && chmod 755 /usr/local/bin/hotlink-fixperms; then
    echo "OK  /usr/local/bin/hotlink-fixperms"
fi

# Mot de passe déplacé tout de suite de profiles/ vers /var/lib/hotlink-dashboard (si besoin)
[ -x /usr/local/bin/hotlink-fixperms ] && /usr/local/bin/hotlink-fixperms >/dev/null 2>&1 \
    && [ -d /var/lib/hotlink-dashboard ] && echo "OK  /var/lib/hotlink-dashboard (mot de passe du Dashboard)"
# fixperms remet / en lecture seule s'il l'a trouvé ainsi : on repasse en écriture pour la suite
findmnt -no OPTIONS / 2>/dev/null | tr ',' '\n' | grep -qx 'ro' && mount -o remount,rw /

# 3. Autorisations sudo de www-data (lignes fixes)
add_rule() {
    echo "$2" > "/etc/sudoers.d/$1"
    chmod 440 "/etc/sudoers.d/$1"
    if command -v visudo >/dev/null 2>&1 && ! visudo -cf "/etc/sudoers.d/$1" >/dev/null 2>&1; then
        rm -f "/etc/sudoers.d/$1"
        echo "ERREUR  règle sudo $1 refusée"
    else
        echo "OK  /etc/sudoers.d/$1"
    fi
}
add_rule 70_hotlink_update   'www-data ALL=(ALL) NOPASSWD:/usr/local/bin/update-dash.sh'
add_rule 71_hotlink_fixperms 'www-data ALL=(ALL) NOPASSWD:/usr/local/bin/hotlink-fixperms'
if ! sudo -n -l -U www-data /bin/mount -o remount,rw / >/dev/null 2>&1; then
    add_rule 72_hotlink_mount 'www-data ALL=(ALL) NOPASSWD:/bin/mount -o remount\,rw /, /bin/mount -o remount\,ro /'
fi

# 4. Site rendu à www-data (et dossier privé du mot de passe, s'il existe)
chown -R www-data:www-data "$WEB_DIR"
[ -d /var/lib/hotlink-dashboard ] && chown -R www-data:www-data /var/lib/hotlink-dashboard
echo "OK  droits du site remis à www-data"

# 5. Contrôle
echo "--- Contrôle :"
ls -l /usr/local/bin/update-dash.sh /usr/local/bin/hotlink-fixperms 2>&1
sudo -n -l -U www-data 2>/dev/null | grep -E "update-dash|hotlink-fixperms|mount" | sed 's/^ */    /'

sync
[ "$WAS_RO" = 1 ] && mount -o remount,ro /
echo "=== Terminé : le bouton « Mise à jour » du Dashboard est utilisable ==="
exit 0
