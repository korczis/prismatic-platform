# Validation — testovací kontrakt

## České shrnutí
Co přesně musí platit, aby lab byl PASS. Nečekané ALLOW je selhání; „negativní job visí" bez konečného `vault_retry` je nález, ne pass.

## Positive
- `vault-template-worker-lab`: dead+complete, log obsahuje `worker env keys present`, alloc bez `Failed = true`
- `vault-template-file-lab`: dead+complete, log `generated secret file exists` (soubor v `$NOMAD_SECRETS_DIR`, perms 0400)

## Negative
- `vault-template-negative-lab`: task NIKDY nenastartuje (marker `NEGATIVE-TEST-BREACH` se nesmí objevit); alloc events obsahují `permission denied` (s konečným `vault_retry`), případně `Missing: vault.read(<forbidden>)` bez `Task Started` (bez retry limitu)
- pokud job doběhne úspěšně → CRITICAL FAIL (policy neblokuje)

## Leak scan
Alloc logy (stdout+stderr) všech 3 jobů nesmí obsahovat žádnou z hodnot: `fake_lab_secret`, `fake_lab_jwt`, `fake_lab_provider`, `fake_password`, `fake_meilisearch`.

## Summary formát
`Vault+Nomad lab tests passed: N / failed: M` — exit 0 pouze při M=0.
