# Contrôleur Jenkins de la chaîne CloudNotes
# Construction : docker build -t jenkins-devsecops:1 ci/jenkins
# Les scanners (gitleaks, Semgrep, Checkov, Trivy) tournent dans leurs images officielles,
# lancées par le pipeline avec « docker run --volumes-from jenkins ».
FROM jenkins/jenkins:lts-jdk21
ARG TARGETARCH

USER root
RUN apt-get update \
 && apt-get install -y --no-install-recommends jq curl ca-certificates \
 && rm -rf /var/lib/apt/lists/*

# Client Docker + buildx (le moteur reste celui de la machine hôte, via le socket monté)
COPY --from=docker:cli /usr/local/bin/docker /usr/local/bin/docker
COPY --from=docker:cli /usr/local/libexec/docker/cli-plugins/docker-buildx /usr/local/libexec/docker/cli-plugins/docker-buildx

# cosign et kubectl pour l'architecture de la machine (amd64 ou arm64)
RUN curl -fsSL -o /usr/local/bin/cosign \
      "https://github.com/sigstore/cosign/releases/latest/download/cosign-linux-${TARGETARCH}" \
 && curl -fsSL -o /usr/local/bin/kubectl \
      "https://dl.k8s.io/release/$(curl -fsSL https://dl.k8s.io/release/stable.txt)/bin/linux/${TARGETARCH}/kubectl" \
 && chmod +x /usr/local/bin/cosign /usr/local/bin/kubectl \
 && docker --version && cosign version && kubectl version --client

USER jenkins
# Plugins : configuration as code, création du job, pipelines, Git, secrets, horodatage, vue des étapes
RUN jenkins-plugin-cli --plugins \
      configuration-as-code job-dsl workflow-aggregator git \
      credentials-binding plain-credentials timestamper pipeline-stage-view
