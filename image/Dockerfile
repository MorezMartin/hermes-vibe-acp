# =============================================================================
# hermes-vibe — image du runtime vibe (CLI `mistral-vibe` 3.2.0 + `vibe-acp`)
# consommée par le plugin model-provider `vibe-acp` de ce dépôt.
# -----------------------------------------------------------------------------
# Image AUTONOME, sans couplage à une image Hermes : `FROM python:3.12-slim`,
# venv dédié sous /opt/hermes-vibe. Elle ne contient QUE le runtime et les
# assets versionnés du dépôt — ni clé, ni config propre à un profil.
#
# Référence publiée : marty314/hermes-vibe:v3.2.0 (Docker Hub). Elle est
# déposée sur un PVC par un initContainer `seed-vibe` (seed-if-missing) côté
# infra k8s.git (hermes/values-agent.yaml) ; ce dépôt ne duplique pas ces
# manifestes. Build amont (kaniko) : hermes/vibe-image/ du même repo d'infra.
#
# Contexte de build = RACINE du dépôt (les COPY lisent assets/ et le plugin) :
#   docker build -f image/Dockerfile -t marty314/hermes-vibe:v3.2.0 .
#   bash image/build-local.sh          # même chose, tag déduit du pin ci-dessous
#
# Aucun `ENV VIBE_HOME` : la config et la clé appartiennent au volume du
# consommateur ($VIBE_HOME du profil). Une valeur ici piégerait logs, sessions
# et plugins dans la couche image (root, non inscriptible à l'exécution).
# Aucun wrapper de sélection de clé : ce dépôt n'en versionne aucun
# (l'image d'infra embarque son `vibe-acp-keymap`) — rien n'est inventé ici.
# =============================================================================
FROM python:3.12-slim

# 1) venv dédié + pin EXACT du CLI. Le wheel publie trois console_scripts :
#    vibe, vibe-acp, vibe-app-server — `vibe-acp` est le binaire lancé en
#    subprocess par le provider, son absence doit casser le build, pas la
#    première session.
RUN set -eux; \
    python -m venv /opt/hermes-vibe/venv; \
    /opt/hermes-vibe/venv/bin/python -m pip install --no-cache-dir --no-input --upgrade pip; \
    /opt/hermes-vibe/venv/bin/python -m pip install --no-cache-dir --no-input "mistral-vibe==3.2.0"; \
    test -x /opt/hermes-vibe/venv/bin/vibe-acp; \
    test -x /opt/hermes-vibe/venv/bin/vibe; \
    /opt/hermes-vibe/venv/bin/vibe --version

# 2) Config vibe minimale utilisable telle quelle (télémétrie off), identique
#    au défaut de scripts/bootstrap.sh §3 : vibe démarre sans `vibe --setup`.
#    La config riche (modèles, agents, hooks du gate) reste un TEMPLATE rendu
#    à l'installation par scripts/install-vibe-config.sh : les fichiers de
#    assets/vibe/ contiennent des placeholders __VIBE_*__, ils ne sont donc
#    jamais activés en l'état par l'image.
RUN set -eux; \
    printf '%s\n' \
      '# Config vibe minimale — télémétrie off (cf. scripts/bootstrap.sh §3).' \
      '# Le reste (modèles, agents, hooks) vient du $VIBE_HOME du profil.' \
      'enable_telemetry = false' \
      > /opt/hermes-vibe/vibe-config.toml

# 3) Assets versionnés du dépôt — seules sources, jamais réécrites ici :
#    - assets/vibe/ : templates config.toml, agents/, hooks.toml, hooks/ ;
#    - plugin.yaml + __init__.py : le provider Hermes lui-même, pour qu'un
#      seed puisse installer le plugin sans cloner le dépôt.
COPY assets/vibe/ /opt/hermes-vibe/assets/vibe/
COPY plugin.yaml __init__.py /opt/hermes-vibe/plugin/vibe-acp/

# 4) Garde-fous de fin de build : binaires exécutables, pin réellement
#    installé, assets présents, et AUCUNE clé en dur (ni littéral sk-*, ni
#    affectation api_key = "…" dans les fichiers embarqués).
RUN set -eux; \
    test -x /opt/hermes-vibe/venv/bin/vibe-acp; \
    test -f /opt/hermes-vibe/vibe-config.toml; \
    test -f /opt/hermes-vibe/assets/vibe/config.toml; \
    test -f /opt/hermes-vibe/plugin/vibe-acp/plugin.yaml; \
    test -f /opt/hermes-vibe/plugin/vibe-acp/__init__.py; \
    v="$(/opt/hermes-vibe/venv/bin/vibe --version 2>&1 | head -1)"; \
    case "$v" in *3.2.0*) ;; *) echo "vibe --version inattendu: $v" >&2; exit 1 ;; esac; \
    if grep -REqi '(sk-[A-Za-z0-9_-]{16,}|(api_key|MISTRAL_API_KEY)[[:space:]]*=[[:space:]]*"[^"$])' \
         /opt/hermes-vibe/vibe-config.toml /opt/hermes-vibe/assets /opt/hermes-vibe/plugin; then \
      echo "secret en dur détecté dans l'image" >&2; exit 1; \
    fi

# Pas de WORKDIR hors du venv, pas d'ENTRYPOINT : l'image est un fournisseur de
# binaires (le consommateur choisit son exécutable et son $VIBE_HOME).
