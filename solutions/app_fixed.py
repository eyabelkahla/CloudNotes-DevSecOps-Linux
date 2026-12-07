# CloudNotes - version CORRIGÉE de référence
#  - requête paramétrée (TP 2), debug désactivé (TP 2)
#  - en-têtes de sécurité HTTP (TP 4)
#  - journalisation des requêtes suspectes (TP 8)
import logging
import sqlite3
from urllib.parse import quote

from flask import Flask, jsonify, request

logging.basicConfig(level=logging.INFO)
log = logging.getLogger("cloudnotes")
# Journal d'accès de Werkzeug remplacé par le nôtre (format stable, sans codes couleur)
logging.getLogger("werkzeug").setLevel(logging.WARNING)

app = Flask(__name__)


def get_db():
    db = sqlite3.connect(":memory:")
    db.row_factory = sqlite3.Row
    db.execute("CREATE TABLE notes (id INTEGER PRIMARY KEY, owner TEXT, body TEXT)")
    db.executemany(
        "INSERT INTO notes (id, owner, body) VALUES (?, ?, ?)",
        [(1, "alice", "note publique"), (2, "bob", "note privee de bob")],
    )
    return db


@app.after_request
def security_headers(resp):
    resp.headers["X-Content-Type-Options"] = "nosniff"
    resp.headers["Content-Security-Policy"] = "default-src 'none'"
    resp.headers["X-Frame-Options"] = "DENY"
    resp.headers["Cache-Control"] = "no-store"
    return resp


@app.after_request
def access_log(resp):
    # Une ligne par requête, lue par le SIEM (TP 8) : IP, méthode, chemin encodé, code HTTP
    log.info('acces %s "%s %s" %s', request.remote_addr, request.method,
             quote(request.path, safe="/"), resp.status_code)
    return resp


@app.route("/notes/<nid>")
def get_note(nid):
    if not nid.isdigit():
        # Trace sans donnée sensible : l'identifiant reçu (tronqué) et l'IP source
        log.warning("requete suspecte : id=%r depuis %s", nid[:100], request.remote_addr)
        return jsonify({"erreur": "identifiant invalide"}), 400
    db = get_db()
    rows = db.execute("SELECT * FROM notes WHERE id = ?", (nid,)).fetchall()
    return jsonify([dict(r) for r in rows])


if __name__ == "__main__":
    app.run(host="0.0.0.0", port=5000)  # nosemgrep: python.flask.security.audit.app-run-param-config.avoid_app_run_with_bad_host -- nécessaire pour Kubernetes
