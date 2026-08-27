---
description: OSINT adaptéry a důkazní řetězec — tichý false negative, provenance a chování při selhání parsování.
paths:
  - "apps/prismatic_osint_sources/**/*.ex"
  - "apps/prismatic_dd/**/*.ex"
  - "apps/**/lib/**/osint/**/*.ex"
---

# OSINT a důkazy

## Nejzávažnější vada v této doméně: tichý false negative

Adaptér, který při **selhání parsování** vrátí `{:ok, []}`, hlásí volajícímu „prověřeno, nic
nenalezeno". U sankčního nebo soudního screeningu je to nerozlišitelné od čistého výsledku — a je
to nejhorší možná odpověď.

- Selhání parsování, HTTP chyba, změna schématu a timeout → **`{:error, důvod}`**, nikdy `{:ok, []}`.
- `{:ok, []}` smí znamenat výhradně „zdroj odpověděl korektně a shoda opravdu není".
- Ke každému adaptéru patří test, který podstrčí poškozenou odpověď a tvrdí, že se vrátí `:error`.
  Vzor: `apps/prismatic_osint_sources/test/.../sanctions/`.

## Provenance

Každé tvrzení, které se dostane do reportu, nese zdroj, čas získání a míru jistoty. Tvrzení bez
doložitelného původu se do výstupu nedostane. Neodvozuj jistotu z toho, že to řekly dva zdroje,
pokud oba čerpají ze třetího.

## Rate limit a etika

Respektuj limity zdroje a `robots.txt`. Sběr dat se drží deklarovaného účelu; neagreguj osobní
údaje napříč zdroji nad rámec zadání.
