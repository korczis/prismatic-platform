# Local Secrets Management

**Audience**: Developers running Prismatic locally on macOS.
**Goal**: Keep API keys, tokens, and other credentials out of your working
tree — no plaintext on disk, even in gitignored files.

---

## Why this matters

`.envrc.local` is gitignored, so secrets there never reach the remote. That
seems safe, but it isn't:

- **Backups, sync clients, and indexers read the file.** Time Machine,
  Dropbox, Spotlight, and Cursor's workspace indexer all happily ingest
  plaintext secrets from gitignored files.
- **Screen shares and screenshots leak the values.** A secret only needs
  to appear once in a recording or a shared tmux pane to be compromised.
- **Commented credentials are still credentials.** `# export FOO="sk-..."`
  is just as leaked as the uncommented version the moment anyone reads the file.

The Prismatic convention on macOS is **Keychain-backed lookups**. Your
`.envrc.local` holds only the names of secrets to load, not their values.

---

## The pattern

### Helper: `load_keychain_secret`

Defined once in committed `.envrc`:

```bash
load_keychain_secret() {
  local name="${1:?secret name required (e.g. gemini-api-key)}"

  if ! command -v security >/dev/null 2>&1; then
    return 0  # fall back to empty on non-macOS
  fi

  security find-generic-password -a "$USER" -s "prismatic.${name}" -w 2>/dev/null || true
}
```

- Addresses the secret by `prismatic.<name>` as a **unique service string**.
- Returns empty-string silently when the item is missing, the Keychain is
  locked, or the `security` binary is not available (Linux CI safe).
- **Never** uses the `-l` (label) flag for lookup — macOS `security`
  silently ignores label mismatches and will return the wrong item.

### Storage

Add or rotate a secret:

```bash
security add-generic-password \
  -a "$USER" \
  -s prismatic.<kebab-case-name> \
  -w "<the-secret>" \
  -U
```

- `-a "$USER"` — scoped to your login account
- `-s prismatic.<name>` — the unique service identifier
- `-w "<value>"` — the secret value (prompted if omitted; pass explicitly
  only when you're sure the command won't hit shell history)
- `-U` — update if the item already exists (idempotent)

Inspect via Keychain Access.app or:

```bash
security find-generic-password -a "$USER" -s prismatic.<name> -w
```

### Consumption (in `.envrc.local`)

```bash
export GEMINI_API_KEY="$(load_keychain_secret gemini-api-key)"
export GOOGLE_API_KEY="$GEMINI_API_KEY"  # alias if needed
```

Every secret line is mechanical: one function call, no literal.

---

## Initial setup for a fresh checkout

Run once per workstation, per secret:

```bash
# 1. Stash the key (one time)
security add-generic-password -a "$USER" -s prismatic.gemini-api-key \
  -w "YOUR_REAL_KEY" -U

# 2. Reload direnv
direnv allow

# 3. Verify the round-trip
scripts/check-gemini.sh
```

Expected output:

```
🔑 Auth check: GET /v1beta/models
✅ Auth OK
🧪 generateContent: gemini-2.5-flash
✅ gemini-2.5-flash responded with content
```

---

## Adding a new secret

1. **Pick a name** — kebab-case, namespaced under `prismatic.`.
   Examples: `prismatic.openrouter-api-key`, `prismatic.gitlab-token`.

2. **Store it**:

   ```bash
   security add-generic-password -a "$USER" \
     -s prismatic.my-service-key -w "$MY_KEY" -U
   ```

3. **Add the export to `.envrc.local`**:

   ```bash
   export MY_SERVICE_KEY="$(load_keychain_secret my-service-key)"
   ```

4. **Reload and verify**:

   ```bash
   direnv allow
   echo "len=${#MY_SERVICE_KEY}"
   ```

That's it. No plaintext on disk at any step.

---

## Rotating a secret

```bash
# 1. Update the Keychain entry (the -U flag makes this idempotent)
security add-generic-password -a "$USER" \
  -s prismatic.gemini-api-key -w "NEW_KEY" -U

# 2. Reload direnv so the subshell picks up the new value
direnv reload

# 3. Smoke-test if a smoke script exists
scripts/check-gemini.sh
```

Zero files touched. Zero commits needed.

---

## Listing all Prismatic secrets in your Keychain

```bash
security dump-keychain | grep -A1 "prismatic\." | grep '"svce"'
```

Or, more usefully, inspect them visually:

```bash
open /Applications/Utilities/Keychain\ Access.app
# → search for "prismatic."
```

---

## Migrating an existing plaintext `.envrc.local`

If you have legacy plaintext credentials sitting in `.envrc.local`:

1. **Audit** — grep for anything that looks like a credential:

   ```bash
   grep -nE 'sk-proj|sk-ant-[A-Za-z0-9]{20}|AIza[A-Za-z0-9_-]{30,}|glpat|ghp_' .envrc.local
   ```

2. **For each hit**, move it:

   ```bash
   # Read current value (temporarily)
   current_value=$(bash -c 'source .envrc && echo "$GEMINI_API_KEY"')

   # Stash it
   security add-generic-password -a "$USER" \
     -s prismatic.gemini-api-key -w "$current_value" -U

   # Replace the plaintext line manually in .envrc.local:
   #   export GEMINI_API_KEY="<literal>"
   # becomes:
   #   export GEMINI_API_KEY="$(load_keychain_secret gemini-api-key)"

   # Clear the local variable
   unset current_value
   ```

3. **Re-audit** — the grep from step 1 should return nothing.

4. **Assume the plaintext is already leaked** and rotate each credential
   at its issuer (Google AI Studio, OpenAI, Anthropic, GitLab, etc.). A
   secret that has ever been on disk in plaintext should be considered
   compromised unless you can prove nothing has read the file.

---

## Linux / CI compatibility

`load_keychain_secret` is a no-op on non-macOS: it returns an empty string.
This means:

- **Linux dev machines** — the plaintext fallback pattern still works. Add
  a conditional at the bottom of `.envrc.local`:

  ```bash
  # Linux fallback — keep plaintext out of git history at all costs
  if [[ "$(uname -s)" != "Darwin" && -z "$GEMINI_API_KEY" ]]; then
    export GEMINI_API_KEY="${GEMINI_API_KEY_PLAINTEXT:-}"
  fi
  ```

  And set `GEMINI_API_KEY_PLAINTEXT` in your shell rc file (not the
  project repo).

- **CI** — never set real secrets for local-dev scripts. Scripts like
  `scripts/check-gemini.sh` detect the unset case and exit 0 (skip), so
  they are safe to include in CI pipelines without provisioning keys.

---

## Doctrine compliance

This pattern satisfies:

- **SEAL** — No hardcoded secrets on disk. Keychain storage is encrypted at
  rest with the user's login password.
- **NWB** — No backwards-compatibility shim to plaintext. Existing plaintext
  lines are replaced in full, not augmented.
- **NMND** — The Keychain address is a single source of truth. Rotation is a
  single command, not a file edit.
- **DOCS** — This document is the single source of truth for the pattern.

See also:

- [`.envrc`](../../.envrc) — `load_keychain_secret` implementation
- [`.envrc.example`](../../.envrc.example) — template consumers can copy
- [`scripts/check-gemini.sh`](../../scripts/check-gemini.sh) — reference
  smoke-test pattern for upstream connectivity
- [`scripts/test-check-gemini.sh`](../../scripts/test-check-gemini.sh) —
  self-test covering the helper + the smoke test
- [`apps/prismatic_web/lib/prismatic_web/kernel/llm_provider.ex`](../../apps/prismatic_web/lib/prismatic_web/kernel/llm_provider.ex) —
  `api_key_configured?/1` placeholder rejection (rejects stale dev
  fallbacks even when they reach `Application.get_env`)
