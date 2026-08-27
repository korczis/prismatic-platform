---
description: Ecto, migrace a úložiště — polyglot persistence, cache a zakázané backendy.
paths:
  - "apps/**/lib/**/repo.ex"
  - "apps/**/lib/**/schema/**/*.ex"
  - "apps/**/priv/repo/migrations/**/*.exs"
  - "apps/**/lib/**/storage/**/*.ex"
---

# Úložiště a data

## Ecto

- Migrace musí být vratná: `up`/`down` nebo `change`, který Ecto umí obrátit. Nevratnou migraci
  napiš explicitně a napiš proč.
- Index přidávej ke každému sloupci, na který se filtruje nebo joinuje. Chybějící index je
  nejčastější příčina pomalých dotazů v tomto repu.
- V produkci `create index(..., concurrently: true)` a v té migraci `@disable_ddl_transaction true`.
- Nikdy neinterpoluj do `Repo.query/fragment` — SEAL to blokuje a je to SQL injection.

## Cache

Cache staví na **ETS → DETS → Mnesia/Memento → Cachex**. `Nebulex.Local` je ETS, tedy paměť —
potřebuješ-li přežít restart, použij DETS.

**Redis se v tomto projektu nepoužívá.** Nenavrhuj ho ani jako variantu.

## Mix.env

`Mix.env/0` v runtime kódu spadne v release. Rozhodnutí podle prostředí patří do compile-time
konfigurace nebo do `Application.get_env/3`.
