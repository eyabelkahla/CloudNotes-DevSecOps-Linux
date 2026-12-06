#!/bin/bash
# Mini-SIEM du TP 8 (version conteneur local) : compte les requêtes suspectes
N=$(docker logs app 2>&1 | grep -c "suspecte")
if [ "$N" -gt 5 ]; then
  echo "ALERTE : $N requetes suspectes (> 5)"; exit 1
else
  echo "OK : $N requetes suspectes"
fi
