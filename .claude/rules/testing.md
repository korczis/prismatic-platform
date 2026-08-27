---
description: Testy — regresní povinnost, tagy, rychlá vs. plná sada a co běží v CI.
paths:
  - "apps/**/test/**/*.exs"
  - "test/**/*.exs"
  - "e2e-playwright/**"
---

# Testy

## Povinnost

Každá oprava chyby má regresní test, který **bez opravy selže**. Ověř to: nejdřív test, pak fix.
Test, který projde i na rozbitém kódu, nic nedokazuje.

## Tagy

V repozitáři se používají `:unit`, `:integration`, `:property`, `:benchmark`, `:slow`,
`:external_api`, `:nclb`. `mix check.ci` vylučuje `integration`, `e2e`, `slow`, `property`,
`performance` a `external`. Tag, který nevyloučíš, poběží na každý push — netaguj jako `:unit` něco,
co sahá na síť nebo databázi.

## Spouštění

- `just test fast` během práce, `just test all` před dokončením.
- Cílené: `mix test apps/<app>/test/cesta/k_testu.exs:42`.
- E2E leží v `e2e-playwright/`. Nová route potřebuje Playwright fixture a E2E test.

## Asserce

Nepiš asserci na počet souborů ani na velikost katalogu jako náhradu za test chování — z takové
asserce se stane podlaha, která brání úklidu. Testuj, že věc **funguje**, ne že existuje.
