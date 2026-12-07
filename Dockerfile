# Image durcie de CloudNotes, construite à partir du code du dépôt (app.py).
FROM python:3.12-slim

# Correctifs de sécurité Debian publiés depuis la sortie de l'image de base (TP 3)
RUN apt-get update && \
    apt-get upgrade -y && \
    apt-get install -y --only-upgrade \
      openssl libssl3t64 openssl-provider-legacy && \
    rm -rf /var/lib/apt/lists/*

WORKDIR /app
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt

# Code lisible mais non modifiable par l'application (644, propriétaire root)
COPY --chmod=644 app.py .

# Utilisateur non-root, identifié par un UID numérique (vérifiable par Kubernetes)
RUN useradd -u 10001 -M -s /usr/sbin/nologin appuser
USER 10001

EXPOSE 5000
CMD ["python", "app.py"]
