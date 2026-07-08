# Bootstrap — pořadí a příkazy

## České shrnutí
Závazné pořadí: **start → bootstrap → run-jobs → test** (JWKS fetch při konfiguraci `jwt-nomad` vyžaduje běžící Nomad).

## Kroky

1. `scripts/vault-nomad-lab-start.sh` — vault dev (pokud neběží; guard inmem), render `output/nomad-vault-lab.hcl` z `config/nomad-vault-lab.example.hcl`, start nomad agenta, čekání na node ready.
2. `scripts/vault-nomad-lab-bootstrap.sh` — kv-v2 mount, FAKE seed (worker/shared/negative_test), policies (worker+negative; `nomad-server-lab` se NEloaduje — legacy), `vault auth enable -path=jwt-nomad jwt`, config s `jwks_url`, 2 JWT role.
3. `scripts/vault-nomad-lab-run-jobs.sh` — validate + run 3 jobů, statusy do `output/*.json`.
4. `scripts/vault-nomad-lab-test.sh` — positive/negative/leak; exit 0 jen při 100 %.

## Token handling
Žádný Nomad server token neexistuje (WI). `output/nomad-vault-token.env` je prázdný marker s vysvětlením. Lab root token je fixní fake (`lab-root-token-FAKE`) a nikdy nenese reálná data — dev server je inmem.

## Evidence
Úspěšný běh 2026-07-07, 6/6 — `04-findings.md`.
