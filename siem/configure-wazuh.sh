#!/usr/bin/env bash
# Prépare Wazuh à recevoir les journaux de CloudNotes et déploie Fluent Bit dans le cluster.
# Usage : bash siem/configure-wazuh.sh ~/wazuh-docker/single-node
# À relancer après un « docker compose down / up » de Wazuh (le manager perd le réseau kind).
set -euo pipefail
KIT="$(cd "$(dirname "$0")/.." && pwd)"
WZ="${1:?Indiquez le dossier wazuh-docker/single-node}"
CONF="$WZ/config/wazuh_cluster/wazuh_manager.conf"

# 1. Réception syslog UDP 514 (ajoutée une seule fois, après le premier bloc <remote>)
if ! grep -q '<connection>syslog</connection>' "$CONF"; then
  perl -0pi -e 's|</remote>|</remote>\n\n  <remote>\n    <connection>syslog</connection>\n    <port>514</port>\n    <protocol>udp</protocol>\n    <allowed-ips>10.0.0.0/8</allowed-ips>\n    <allowed-ips>172.16.0.0/12</allowed-ips>\n    <allowed-ips>192.168.0.0/16</allowed-ips>\n  </remote>|' "$CONF"
  echo "[1/4] Bloc <remote> syslog ajouté à $CONF"
else
  echo "[1/4] Réception syslog déjà configurée"
fi
(cd "$WZ" && docker compose restart wazuh.manager >/dev/null)

WM=$(docker ps --filter "name=wazuh.manager" --format '{{.Names}}' | head -1)
[ -n "$WM" ] || { echo "Manager Wazuh introuvable (docker compose up -d lancé ?)"; exit 1; }

# 2. Brancher le manager sur le réseau du cluster kind
docker network connect kind "$WM" 2>/dev/null || true
echo "[2/4] $WM branché sur le réseau kind"

# 3. Décodeurs et règles CloudNotes
docker cp "$KIT/siem/local_decoder.xml" "$WM":/var/ossec/etc/decoders/local_decoder.xml
docker cp "$KIT/siem/local_rules.xml"   "$WM":/var/ossec/etc/rules/local_rules.xml
docker exec "$WM" chown wazuh:wazuh /var/ossec/etc/decoders/local_decoder.xml /var/ossec/etc/rules/local_rules.xml
docker exec "$WM" /var/ossec/bin/wazuh-control restart >/dev/null
echo "[3/4] Règles 100100-100103 installées, manager redémarré"

# 4. Fluent Bit pointe vers l'adresse du manager sur le réseau kind
WIP=$(docker inspect -f '{{(index .NetworkSettings.Networks "kind").IPAddress}}' "$WM")
sed "s|WAZUH_IP|$WIP|" "$KIT/platform/fluent-bit.yaml" | kubectl apply -f - >/dev/null
kubectl -n logging rollout restart daemonset/fluent-bit >/dev/null
echo "[4/4] Fluent Bit déployé, envoie vers $WIP:514/udp"
