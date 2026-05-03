# NLLB Ratchet Test Fixtures

Fixture tree consumed by [`test/scripts/test-validate-promo-broken-refs.sh`](../../scripts/test-validate-promo-broken-refs.sh).

## Layout

```
content/
  glossary/
    test-existing.md              # resolution target
  blog/
    test-with-broken.md           # 1 broken ref -> /glossary/missing-target/
    test-with-good.md             # 1 valid ref -> /glossary/test-existing/
    test-exempt.md                # NLLB:ABS_OK + broken ref (must be ignored)
    test-fenced.md                # broken refs inside ``` and ~~~ fences (must be ignored)
```

## Invariants Verified

The fixture exercises all eight invariants of `scripts/validate-promo-broken-refs.sh`:

1. `check` exit 1 when current > baseline
2. `check` exit 0 when current <= baseline
3. `--update` writes current count to baseline files
4. `--report` outputs distribution by section + top targets
5. Path-anchoring works from any CWD (mix cmd umbrella context)
6. Code-fence stripping (refs in markdown code blocks are ignored)
7. NLLB:ABS_OK marker exempts the file
8. Section discovery via `ls $CONTENT` is dynamic (new section dirs auto-include)

## How the test harness uses these

The test harness copies this fixture into a throwaway temporary git repo, points
`CONTENT` and the baseline files at the temp paths, and re-runs the script in
isolated sandboxes per assertion. The on-disk fixture itself is never mutated.

## Manažerské shrnutí

Tento adresář drží minimální obsahový strom, na kterém testovací harness ověřuje
chování NLLB ratchet skriptu. Žádný soubor zde se nesmí měnit ručně bez aktualizace
testovacího skriptu — fixture a test jsou těsně provázané.
