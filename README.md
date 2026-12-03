# hermes-vibe-acp

Plugin [Hermes](https://hermes-agent.nousresearch.com) **model-provider** qui utilise
**Mistral Vibe CLI** comme cerveau de code via l'**ACP** : Hermes orchestre
(sessions, mémoire, prompts), Vibe exécute (édition, grep, skills, hooks), et un
gate de review optionnel force une relecture lecture-seule avant de conclure.

Invariable : Hermes ↔ ACP ↔ Vibe. Modèles, chemins, clés = variables d'env
(voir le tableau dans [SPEC.md](SPEC.md)).

## Setup rapide

```bash
# 1. Runtime vibe (venv persistant + symlinks) — F = racine persistante
F=$HOME/.local/share/hermes-vibe-acp bash scripts/bootstrap.sh

# 2. Config vibe headless (remplace les placeholders par vos modeles)
export VIBE_ACP_MODEL=<modele-economique> VIBE_REVIEW_MODEL=<modele-de-review>
export MISTRAL_API_KEY=<cle-api>
bash scripts/install-vibe-config.sh

# 3. Enregistrer le provider dans Hermes
cp -r . $HERMES_HOME/plugins/model-providers/vibe-acp/
hermes -p <profil> --provider vibe-acp --model <modele-economique> -z "ping"
```

Détails : [docs/SETUP.md](docs/SETUP.md) · Gate de review : [docs/REVIEW-GATE.md](docs/REVIEW-GATE.md) · Multi-paquets/parallelisme : [docs/MULTI-PACKET.md](docs/MULTI-PACKET.md) ·
Spécification & pièges connus : [SPEC.md](SPEC.md)

## Image Docker

Le runtime peut aussi être livré en image, sans pip ni bootstrap sur l'hôte :
venv `mistral-vibe==3.2.0` (console_scripts `vibe`, `vibe-acp`,
`vibe-app-server`) sous `/opt/hermes-vibe/venv`, config minimale
(`enable_telemetry = false`), templates `assets/vibe/` (placeholders `__VIBE_*__`,
rendus par `scripts/install-vibe-config.sh`) et le plugin
(`plugin.yaml`, `__init__.py`). `image/Dockerfile` est autonome
(`FROM python:3.12-slim`), sans `ENV VIBE_HOME` et sans aucun secret.

Pas de wrapper de sélection de clé dans cette image : ce dépôt n'en versionne
aucun (l'image d'infra embarque son propre `vibe-acp-keymap`) — rien n'est
inventé ici. La clé reste lue par vibe depuis `MISTRAL_API_KEY` /
`$VIBE_HOME/.env`, portée par l'environnement du consommateur.

**Image publique de référence : `marty314/hermes-vibe:v3.2.0` sur Docker Hub.**

```bash
docker run --rm marty314/hermes-vibe:v3.2.0 /opt/hermes-vibe/venv/bin/vibe --version
# attendu : vibe 3.2.0
```

Construire soi-même (contexte = racine du dépôt, tag déduit du pin) :

```bash
bash image/build-local.sh
IMAGE=monorg/hermes-vibe TAG=dev ENGINE=podman bash image/build-local.sh
```

Le pin `mistral-vibe` du Dockerfile est la source unique du tag : le script
refuse un `VIBE_VERSION` divergent, et le build échoue si `vibe-acp` n'est pas
exécutable, si `vibe --version` ne renvoie pas le pin, ou si une clé en dur
apparaît dans les fichiers embarqués. Bumper = changer le pin **et** le tag
ensemble (une 3.2.1 existe en amont ; l'image de référence reste 3.2.0). En
cluster, le build amont de référence est kaniko (infra, `hermes/vibe-image/build.sh`).

### Kubernetes — seed par initContainer

Pattern d'infra (repo `k8s.git`, **non dupliqué ici**) : l'initContainer
`seed-vibe` tourne sur `marty314/hermes-vibe:v3.2.0`, lit `/opt/hermes-vibe`
dans sa propre image et le dépose sur le PVC du pod applicatif en
seed-if-missing (`cp -a` uniquement si la destination est absente, puis
`chown`), pour qu'une purge du PVC ou un restart reparte d'un état sain sans
intervention humaine. Manifestes exacts : `hermes/values-agent.yaml`
(§ `seed-vibe`) et `hermes/vibe-image/README.md` du repo d'infra — volontairement
pas recopiés ici, pour ne pas créer deux sources divergentes.

Si vous ne faites pas confiance à l'image publiée, construisez la vôtre en
amont (`bash image/build-local.sh`, ou kaniko dans votre CI), poussez-la sur
votre registry et épinglez ce tag dans votre initContainer comme dans votre
provider.

## Tests

```bash
python tests/acp_probe.py            # sonde handshake ACP (sans appel facture)
python tests/e2e_tools.py            # M2 outillage/approvals sur stub ACP (sans appel facture)
python tests/e2e_tools.py --live     # idem sur le vrai vibe-acp (appels facturés)
python tests/e2e_vibe_acp.py         # E2E mono-tour (1 appel facture)
python tests/e2e_review_gate.py --scenario B   # gate court-circuite (VIBE_FAST)
```

## Licence

MIT
