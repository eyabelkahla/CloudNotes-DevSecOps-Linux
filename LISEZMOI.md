# Kit CloudNotes – TP DevSecOps, chaîne complète (Linux)

Décompresser dans le dossier personnel puis travailler **toujours** depuis `~/cloudnotes-kit` :

    unzip ~/Downloads/cloudnotes-kit.zip -d ~
    cd ~/cloudnotes-kit

## Code de départ (volontairement vulnérable)

| Fichier | Contenu | TP |
|---|---|---|
| `app.py` | API Flask : injection SQL, mode debug | 2 |
| `requirements.txt` | Flask + `requests==2.19.0` (vulnérable) | 3 |
| `Dockerfile` | Image `python:3.8`, exécution en root | 0, 3 |
| `tf/main.tf` | Bucket S3 public | 6 |
| `k8s/deployment.yaml` | Conteneur privilégié, tag latest, sans limites | 6 |
| `monitor/alert.sh` | Mini-compteur de requêtes suspectes (conteneur local) | 8 |

## Solutions

`solutions/app_fixed.py` (requête paramétrée, en-têtes, journalisation), `solutions/Dockerfile.durci`,
`solutions/Dockerfile.secure`, `solutions/main.fixed.tf`, `solutions/deployment.fixed.yaml`.

## Plateforme de la chaîne complète

| Fichier | Rôle | TP |
|---|---|---|
| `platform/kind-config.yaml` | Cluster kind « devsecops », ports 8080/8081 sur 127.0.0.1 | 0 |
| `platform/namespaces.yaml` | staging, prod (Pod Security « restricted »), security, logging, cicd | 0 |
| `solutions/Dockerfile.secure` | Image durcie construite à partir de `app.py` | 3, 9 |
| `platform/kyverno-policies.yaml` | Signature cosign obligatoire + limites CPU/mémoire | 6 |
| `platform/nodeports.yaml` | Accès à prod (8080) et staging (8081) depuis votre machine | 6 |
| `k8s/app.yaml` | Deployment + Service CloudNotes (profil restricted) | 6, 9 |
| `platform/rbac-ci.yaml` | Compte de service `cicd/ci-deployer` à droits limités | 7, 9 |
| `platform/make-ci-kubeconfig.sh` | kubeconfig du pipeline (credential Jenkins, hors Git) | 9 |
| `siem/local_decoder.xml`, `siem/local_rules.xml` | Décodeurs et règles Wazuh 100100-100103 | 8 |
| `siem/configure-wazuh.sh` | Réception syslog, règles, branchement réseau, Fluent Bit | 8 |
| `platform/fluent-bit.yaml` | Collecte des journaux CloudNotes vers Wazuh | 8 |
| `monitor/attack.sh` | 9 requêtes hostiles (`PORT=5050`, `8080` ou `8081`) | 8 |
| `ci/jenkins/Dockerfile` | Image `jenkins-devsecops:1` : Jenkins LTS + client Docker, cosign, kubectl, plugins | 9 |
| `ci/jenkins/casc.yaml` | Jenkins Configuration as Code : compte `prof`, 4 credentials, job `cloudnotes` | 9 |
| `ci/Jenkinsfile` | Pipeline (à copier à la racine du dépôt) : 10 étapes dont une approbation humaine | 9 |

Dépôt Git : GitHub (dépôt privé créé au TP 0 avec `gh repo create`). Serveur CI/CD : Jenkins.
