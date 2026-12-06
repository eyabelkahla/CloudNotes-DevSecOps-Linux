#!/bin/bash
# Envoie 9 requêtes hostiles vers l'API CloudNotes.
#   PORT=5050 (défaut) : conteneur local « app »
#   PORT=8080          : production dans le cluster kind
#   PORT=8081          : staging dans le cluster kind
PORT=${PORT:-5050}
URL="http://localhost:$PORT"

# On vérifie d'abord que l'API répond : un « envoyé » silencieux ne prouve rien.
if ! curl -s -o /dev/null --max-time 3 "$URL/notes/1"; then
  echo "ERREUR : l'API ne répond pas sur $URL (conteneur ou pod démarré ? bon port ?)"
  exit 1
fi

for p in "1%20OR%201=1" "1;DROP%20TABLE%20notes" "abc" "1'--" "../etc/passwd" \
         "1%20UNION%20SELECT%201" "%27%20OR%20%271" "99999999999x" "<script>"; do
  curl -s --path-as-is -o /dev/null "$URL/notes/$p"
done
echo "9 requetes envoyees vers $URL"
