#!/usr/bin/env bash
# build-local.sh — build LOCAL de l'image hermes-vibe (docker ou podman).
#
# Rien d'obligatoire hormis un moteur de conteneurs et un accès PyPI : le pin
# `mistral-vibe` est lu dans image/Dockerfile, il n'y a pas de version en
# double dans ce script.
#
#   bash image/build-local.sh                     # marty314/hermes-vibe:v3.2.0
#   IMAGE=monorg/hermes-vibe TAG=dev bash image/build-local.sh
#   ENGINE=podman bash image/build-local.sh
#
# Publier : le tag local n'est poussé nulle part. Après validation, pousser
# explicitement avec VOS identifiants (aucun credential n'est stocké ici) :
#
#   docker login ghcr.io                       # ou docker.io, votre compte
#   docker tag marty314/hermes-vibe:v3.2.0 ghcr.io/<vous>/hermes-vibe:v3.2.0
#   docker push ghcr.io/<vous>/hermes-vibe:v3.2.0
#
# En cluster, le build amont de référence passe par kaniko (infra k8s.git,
# hermes/vibe-image/build.sh) : pas de démon docker requis sur les workers.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DOCKERFILE="$ROOT/image/Dockerfile"

IMAGE="${IMAGE:-marty314/hermes-vibe}"
ENGINE="${ENGINE:-}"

# Pin effectif du Dockerfile (source unique de vérité du tag).
PIN="$(grep -oE 'mistral-vibe==[0-9]+(\.[0-9]+)+' "$DOCKERFILE" | head -1 | sed 's/.*==//')"
[ -n "$PIN" ] || { echo "build-local: pin mistral-vibe introuvable dans $DOCKERFILE" >&2; exit 1; }

VIBE_VERSION="${VIBE_VERSION:-$PIN}"
TAG="${TAG:-v$VIBE_VERSION}"

# Un tag qui ne correspond pas au pin produirait une image qui ment sur son
# contenu (le garde-fou `vibe --version` du Dockerfile la rejetterait de toute
# façon, autant échouer ici avec un message clair).
if [ "$VIBE_VERSION" != "$PIN" ]; then
  echo "build-local: VIBE_VERSION=$VIBE_VERSION != pin $PIN du Dockerfile" >&2
  echo "build-local: alignez le pin dans image/Dockerfile puis relancez" >&2
  exit 1
fi

# Moteur : ENGINE explicite, sinon docker, sinon podman.
if [ -z "$ENGINE" ]; then
  if command -v docker >/dev/null 2>&1; then
    ENGINE=docker
  elif command -v podman >/dev/null 2>&1; then
    ENGINE=podman
  else
    echo "build-local: ni docker ni podman dans le PATH" >&2
    exit 1
  fi
fi
command -v "$ENGINE" >/dev/null 2>&1 || { echo "build-local: $ENGINE introuvable" >&2; exit 1; }

echo "build-local: $ENGINE → $IMAGE:$TAG (pin mistral-vibe $PIN, contexte $ROOT)"
# Contexte = racine du dépôt : le Dockerfile lit assets/vibe/ et plugin.yaml.
"$ENGINE" build -f "$DOCKERFILE" -t "$IMAGE:$TAG" "$ROOT"

echo "build-local: image prête → $IMAGE:$TAG"
echo "build-local: vérification rapide :"
echo "  $ENGINE run --rm $IMAGE:$TAG /opt/hermes-vibe/venv/bin/vibe --version"
echo "build-local: push non effectué (voir l'en-tête pour la procédure avec vos identifiants)."
