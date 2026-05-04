# Promo Deploy Setup

> ⚠️ **Build safety**: All Zola builds (local and CI) MUST go through
> `sites/promo/scripts/safe-zola-build.sh`. Direct calls to `zola build` /
> `zola serve` are forbidden — they were the root cause of 8 GB+ memory peaks
> and zombie processes documented in **[OPERATIONS_ZOLA.md](./OPERATIONS_ZOLA.md)**.
> Run `just zola-doctor` before any production deploy.

One-time provisioning of the SSH deploy key required by
`.github/workflows/deploy-promo.yml`. The workflow force-pushes the built
static site from `korczis/prismatic-platform` (source repo, where CI runs)
into `prismatic-reality-com/prismatic-promo` (deploy repo, served via GitHub
Pages). Until the key is in place, every workflow run fails at the push step
with a permission-denied error.

## 🇨🇿 Manažerské shrnutí

**Co skript dělá**: Provede jednorázové provisioning SSH deploy klíče (ed25519) potřebného pro GitHub Actions workflow `deploy-promo.yml`. Vygeneruje pár klíčů, veřejnou půlku zaregistruje jako deploy key na cílovém repozitáři `prismatic-reality-com/prismatic-promo` (s write přístupem), soukromou půlku uloží jako Actions secret `PROMO_DEPLOY_SSH_KEY` na zdrojovém repozitáři `korczis/prismatic-platform`. Bez tohoto kroku každý workflow run končí s `Permission denied (publickey)`.

**Kdy spustit**: (a) Při prvním nastavení deploy pipeline na nové klona/orgu. (b) Při rotaci klíče (nejprve smazat starý secret + starý public key). (c) Když CI začne padat s permission-denied chybou proti deploy repu. **Neběhejte** pokud `gh secret list` už ukazuje `PROMO_DEPLOY_SSH_KEY` — skript je idempotentní a vyskočí čistě, ale rotace vyžaduje nejprve smazání starého klíče (jinak zůstane orphan public key na deploy repu).

**Co vyžaduje**: `gh` CLI autentizovaný uživatelem s **admin přístupem** na obou repozitářích (zdrojový pro zápis Actions secretu, cílový pro přidání deploy key), `ssh-keygen` (standard na macOS/Linux), interaktivní terminál (skript se ptá dvakrát — paste-pak-ENTER, pak volitelný deploy trigger). Soukromý klíč nikdy nepřežije na disku po nastavení secretu (cleanup přes `trap` i při Ctrl-C).

## When to run

- First-time setup of the deploy pipeline on a new clone or new GitHub org.
- After rotating the SSH deploy key (delete the old secret and the old public
  key first; see "Rotation" below).
- After CI starts failing with `Permission denied (publickey)` against the
  deploy repo.

Do **not** run if `gh secret list --repo korczis/prismatic-platform` already
shows `PROMO_DEPLOY_SSH_KEY` — the script is idempotent and will exit cleanly,
but if you intend to rotate you must delete first or you will leave an orphan
public key on the deploy repo.

## What it does

1. Pre-flight: verifies `gh` and `ssh-keygen` are installed, `gh` is
   authenticated, you have admin on the source repo (needed to write the
   secret), and ideally admin on the deploy repo (needed to add the deploy
   key). Aborts early if `PROMO_DEPLOY_SSH_KEY` already exists.
2. Generates a fresh `ed25519` keypair to `${TMPDIR:-/tmp}/promo_deploy_$$`
   (PID-suffixed so concurrent runs cannot collide).
3. Prints the public key and pauses, asking you to paste it into
   `https://github.com/prismatic-reality-com/prismatic-promo/settings/keys/new`
   with the **Allow write access** checkbox ticked.
4. Best-effort verifies the key landed via `gh api .../keys`, then writes the
   private half as the `PROMO_DEPLOY_SSH_KEY` secret on the source repo.
5. Shreds the temp keypair (private key never persists to disk after the
   secret is set; cleanup runs even on Ctrl-C via `trap`).
6. Optionally triggers the workflow with `gh workflow run deploy-promo.yml`
   so you can confirm the first push succeeds.

## Requires

- `gh` CLI authenticated as a user with **admin on
  `korczis/prismatic-platform`** (writes Actions secret) and **admin on
  `prismatic-reality-com/prismatic-promo`** (adds deploy key).
- `ssh-keygen` (ships with macOS / any Linux distro).
- An interactive terminal — the script prompts twice (paste-then-press-ENTER,
  then optional deploy trigger).

## Run

```bash
./scripts/provision-promo-deploy-key.sh
```

Override defaults with environment variables if needed:

```bash
SOURCE_REPO=korczis/prismatic-platform \
DEPLOY_REPO=prismatic-reality-com/prismatic-promo \
SECRET_NAME=PROMO_DEPLOY_SSH_KEY \
KEY_TITLE="prismatic-platform deploy-promo workflow (rotated YYYY-MM-DD)" \
  ./scripts/provision-promo-deploy-key.sh
```

## Rotation

```bash
# 1. Delete the old secret on the source repo.
gh secret delete PROMO_DEPLOY_SSH_KEY --repo korczis/prismatic-platform

# 2. Delete the old public key on the deploy repo (web UI):
#    https://github.com/prismatic-reality-com/prismatic-promo/settings/keys

# 3. Re-run the provisioner.
./scripts/provision-promo-deploy-key.sh
```

## Troubleshooting

- **`gh secret set` fails with 403** — you lack admin on the source repo. Ask
  an org owner to grant admin or to run the script themselves.
- **Workflow still fails after provisioning** — confirm the **Allow write
  access** box was ticked when adding the public key. A read-only deploy key
  cannot push. Delete the key, re-run the script, and tick the box.
- **`workflow_dispatch failed`** — the workflow file may not yet be on the
  default branch. Push a commit touching `sites/promo/**` to trigger via the
  `push` event instead.
