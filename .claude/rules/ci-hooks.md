---
description: Git hooky, CI a validační skripty — co reálně blokuje, ratchety a známé pasti.
paths:
  - ".githooks/**"
  - ".github/**"
  - "scripts/**"
  - "mix.exs"
  - ".gitlab-ci.yml"
---

# Hooky, CI a skripty

## Co reálně běží

`.githooks/pre-commit` je vstupní bod a volá **jen čtyři** skripty z `.githooks/pre-commit.d/`
jmenovitě: `03-ai-review-gate`, `44-cze-language-check`, `47-burl-base-url-hygiene`,
`48-cdup-component-duplication`. Zbytek adresáře dispatcher nevolá.

Než napíšeš, že něco vynucuje hook, ověř to v `.githooks/pre-commit`. Doktríny vynucuje
`mix check.doctrines` v Elixiru, ne stejnojmenné shell skripty.

## Bash pasti ověřené v tomto repu

- `set -e` a `((var++))`: při hodnotě 0 vrací výraz nenulový status a skript **tiše skončí**.
  Piš `var=$((var + 1))`.
- BSD `sed` na macOS nezná `\?` ani `\+`. Používej třídy znaků a `*`.
- `git -C "" update-ref` zapíše do **reálného** repozitáře. Testovací skript, který takhle
  nastavuje `refs/remotes/origin/main`, přepíše skutečný ref — ověřuj stav serveru přes
  `git ls-remote`, ne proti lokálnímu refu.
- Prázdný výstup není důkaz nepřítomnosti. Ověř negativní výsledek druhou cestou.

## Ratchety

Soubory v `.aiad/baselines/*.count` drží prahy pro `scripts/validate-*.sh`. **Nemaž je** —
chybějící baseline ratchet tiše přepne do režimu „přijmi cokoli".

Hodnotu **snižuj**, kdykoli počet klesne. **Zvýšit ji smíš jedině tehdy**, když je vyšší počet
prokazatelně starší než tvoje práce — ověř to změřením čistého checkoutu base commitu — a v commit
message uveď commit, který drift způsobil. Zvýšit baseline kvůli porušení, které jsi právě zavedl,
je obejití brány, ne její údržba.

Nejlepší je nedostat se do té situace: commit, který počet mění, má baseline aktualizovat ve stejném
commitu. Když to neudělá, ratchet začne blokovat commity všem ostatním kvůli porušení, které
nezpůsobili.

## Zákaz obcházení

`--no-verify` je zakázáno. Po selhání brány dělej **nový** commit, neamenduj.
