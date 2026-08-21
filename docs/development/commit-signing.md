# Commit Signing (SSH)

Signed commits are configured via SSH keys (`gpg.format=ssh`), not GPG —
reusing the SSH key already used for git remote auth instead of generating
a separate GPG identity.

## Setup

```bash
bash scripts/git/signing-doctor.sh --fix
```

This configures `gpg.format ssh`, `user.signingkey` (first usable key in
`~/.ssh`, preferring `id_ed25519`), `commit.gpgsign true`, and
`gpg.ssh.allowedSignersFile` (for local `git log --show-signature` /
`git verify-commit`) — all in `--global` scope.

Then register the public key with your git hosts so commits show as
"Verified":

- **GitHub**: Settings → SSH and GPG keys → New SSH key → **Key type:
  "Signing Key"**
- **GitLab**: Preferences → GPG Keys (GitLab accepts SSH public keys on
  this page too)

## Diagnose

```bash
bash scripts/git/signing-doctor.sh
```

Runs four checks: base config present, signing key usable right now
(agent/file readable), local verification wired up, and a live end-to-end
test commit in a scratch repo. Non-zero exit if anything is broken.

## Audit recent history

```bash
bash scripts/git/signing-verify-recent.sh [N] [ref]
```

Prints signed/unsigned/unverifiable status for the last `N` commits
(default 20) on `ref` (default `HEAD`). Non-zero exit if any commit in
range is unsigned or has a bad signature.

## Enforcement

`.githooks/pre-commit.d/60-commit-signature-check` is wired into
`.githooks/pre-commit` (Layer 8) and runs on every commit:

- If your `git config user.email` is listed in `scripts/git/signers.allow`
  (matched case-insensitively on email only — display name is
  informational), an unconfigured or broken signing setup **blocks the
  commit**.
- Everyone else gets an advisory reminder only — this keeps other
  contributors and CI checkouts unblocked while enforcing signing for
  registered identities.

Run it manually at any time:

```bash
bash .githooks/pre-commit.d/60-commit-signature-check
```

Add yourself to the enforced list once your setup passes the doctor:

```bash
echo "$(git config --global user.name) <$(git config --global user.email)>" >> scripts/git/signers.allow
```

Bypass (audit-logged to `.aiad/audit/bypass_attempts.jsonl`):

```bash
SKIP_SIGNATURE_CHECK=1 git commit ...
```

Agent lookups (`ssh-add -l`, `gpg --list-secret-keys`) are wrapped in a
5-second timeout — a stuck ssh-agent/gpg-agent (stale socket after
sleep/wake, broken forwarding) blocks the hook for at most 5s instead of
hanging indefinitely.

## Wiring into the dispatcher

`.githooks/pre-commit.d/` scripts are invoked by explicit name from
`.githooks/pre-commit`, not autodiscovered — see Layer 8 there for the
dispatch block wiring this hook in.
