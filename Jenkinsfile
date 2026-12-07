// Pipeline DevSecOps complet - Jenkins (à copier à la racine du dépôt : Jenkinsfile)
// secrets -> SAST -> IaC -> build -> scan image -> signature -> staging -> DAST -> approbation -> production
pipeline {
  agent any

  options {
    timestamps()
    disableConcurrentBuilds()
    timeout(time: 60, unit: 'MINUTES')
  }

  // Jenkins tourne sur votre poste : GitHub ne peut pas l'appeler (webhook). Jenkins interroge donc GitHub.
  triggers { pollSCM('H/2 * * * *') }

  environment {
    CTR      = 'jenkins'               // nom du conteneur Jenkins (pour --volumes-from)
    REG_PUSH = 'localhost:5001'        // registre vu par le moteur Docker
    REG_INT  = 'kind-registry:5000'    // même registre vu depuis le réseau kind
    APP      = 'cloudnotes'
    CHECKS   = 'CKV_AWS_20,CKV_AWS_57,CKV_AWS_53,CKV_AWS_54,CKV_AWS_55,CKV_AWS_56,CKV_K8S_16,CKV_K8S_20,CKV_K8S_23,CKV_K8S_11,CKV_K8S_13'
  }

  stages {
    stage('1. Secrets (gitleaks)') {
      steps {
        sh 'docker run --rm -u 0 --volumes-from "$CTR" -w "$WORKSPACE" zricethezav/gitleaks:latest detect --source "$WORKSPACE" --redact -v --log-opts="HEAD"'
      }
    }

    stage('2. SAST (Semgrep)') {
      steps {
        sh 'docker run --rm -u 0 --volumes-from "$CTR" -w "$WORKSPACE" semgrep/semgrep semgrep scan --config p/python --error --metrics=off .'
      }
    }

    stage('3. IaC (Checkov)') {
      steps {
        sh '''
          docker run --rm -u 0 --volumes-from "$CTR" -w "$WORKSPACE" bridgecrew/checkov \
            -d tf  --framework terraform  --check "$CHECKS" --compact --quiet
          docker run --rm -u 0 --volumes-from "$CTR" -w "$WORKSPACE" bridgecrew/checkov \
            -d k8s --framework kubernetes --check "$CHECKS" --compact --quiet
        '''
      }
    }

    stage('4. Build') {
      steps {
        sh '''
          TAG=$(git rev-parse --short=12 HEAD)
          docker build --provenance=false --pull -t "$REG_PUSH/$APP:$TAG" . \
            || { echo "Image de base non téléchargeable : copie locale"; \
                 docker build --provenance=false -t "$REG_PUSH/$APP:$TAG" .; }
          docker push "$REG_PUSH/$APP:$TAG"
          DIGEST=$(docker inspect --format '{{range .RepoDigests}}{{println .}}{{end}}' "$REG_PUSH/$APP:$TAG" \
                   | grep "^$REG_PUSH/$APP@" | head -1 | cut -d@ -f2)
          echo "$REG_PUSH/$APP:$TAG"    > .image-local
          echo "$REG_INT/$APP@$DIGEST"  > .image
        '''
        script {
          env.IMAGE_LOCAL = readFile('.image-local').trim()
          env.IMAGE       = readFile('.image').trim()
        }
        echo "Image construite : ${env.IMAGE}"
      }
    }

    stage('5. Scan image (Trivy) + SBOM') {
      steps {
        sh '''
          docker run --rm --volumes-from "$CTR" -v trivy-cache:/root/.cache -w "$WORKSPACE" aquasec/trivy \
            image --scanners vuln --severity HIGH,CRITICAL --ignore-unfixed --exit-code 1 "$IMAGE_LOCAL"
          docker run --rm --volumes-from "$CTR" -v trivy-cache:/root/.cache -w "$WORKSPACE" aquasec/trivy \
            image --scanners vuln --format cyclonedx -o "$WORKSPACE/sbom.json" "$IMAGE_LOCAL"
        '''
      }
    }

    stage('6. Signature (cosign)') {
      when { not { changelog '.*\\[skip-sign\\].*' } }
      steps {
        withCredentials([file(credentialsId: 'cosign-key', variable: 'COSIGN_KEY_FILE'),
                         string(credentialsId: 'cosign-password', variable: 'COSIGN_PASSWORD')]) {
          sh '''
            cosign sign --yes --key "$COSIGN_KEY_FILE" --allow-insecure-registry \
              --tlog-upload=false --new-bundle-format=false --use-signing-config=false "$IMAGE"
            cosign verify --key platform/cosign.pub --allow-insecure-registry --insecure-ignore-tlog \
              --new-bundle-format=false "$IMAGE" > /dev/null && echo "Signature vérifiée"
          '''
        }
      }
    }

    stage('7. Staging (Kyverno + Pod Security)') {
      steps {
        withCredentials([file(credentialsId: 'kubeconfig-ci', variable: 'KUBECONFIG')]) {
          sh '''
            sed "s|IMAGE_A_DEPLOYER|$IMAGE|" k8s/app.yaml | kubectl -n staging apply -f -
            kubectl -n staging rollout status deploy/cloudnotes --timeout=180s
          '''
        }
      }
    }

    stage('8. DAST (ZAP dans le cluster)') {
      steps {
        withCredentials([file(credentialsId: 'kubeconfig-ci', variable: 'KUBECONFIG')]) {
          sh '''
            kubectl -n security delete pod zap --ignore-not-found --wait=true
            kubectl -n security run zap --image=ghcr.io/zaproxy/zaproxy:stable --restart=Never \
              --command -- zap-baseline.py -t http://cloudnotes.staging.svc.cluster.local -I
            PHASE=Pending
            for i in $(seq 1 90); do
              PHASE=$(kubectl -n security get pod zap -o jsonpath='{.status.phase}')
              case "$PHASE" in Succeeded|Failed) break ;; esac
              sleep 10
            done
            kubectl -n security logs zap | tail -40
            echo "Pod ZAP : $PHASE"
            [ "$PHASE" = "Succeeded" ]
          '''
        }
      }
    }

    stage('9. Approbation') {
      steps {
        timeout(time: 30, unit: 'MINUTES') {
          input message: "Déployer ${env.IMAGE} en production ?", ok: 'Déployer'
        }
      }
    }

    stage('10. Production') {
      steps {
        withCredentials([file(credentialsId: 'kubeconfig-ci', variable: 'KUBECONFIG')]) {
          sh '''
            sed "s|IMAGE_A_DEPLOYER|$IMAGE|" k8s/app.yaml | kubectl -n prod apply -f -
            kubectl -n prod rollout status deploy/cloudnotes --timeout=180s
          '''
        }
      }
    }
  }

  post {
    always  { archiveArtifacts artifacts: 'sbom.json', allowEmptyArchive: true }
    success { echo "PIPELINE VERT : ${env.IMAGE} en production" }
    failure { echo 'PIPELINE ROUGE : livraison bloquée' }
  }
}
