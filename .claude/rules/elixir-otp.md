---
description: Elixir a OTP — vzory blokované doktrinální bránou ZERO/PERF a pravidla pro supervizi a procesy.
paths:
  - "apps/**/*.ex"
  - "apps/**/*.exs"
---

# Elixir / OTP

## Vzory, které zablokují commit (ZERO)

Vynucuje `mix check.doctrines` — `apps/prismatic/lib/mix/tasks/check/doctrines/zero.ex`.

| Zakázáno | Místo toho |
|---|---|
| `rescue` bez typu, `rescue _ ->` | `rescue e in [ArgumentError] ->` s konkrétním typem |
| `rescue ... -> :ok \| nil \| :error` (umlčená chyba) | zaloguj nebo propaguj chybu explicitně |
| `String.to_atom/1` | `String.to_existing_atom/1` s whitelistem |
| `raise "text"` | `defexception` a typovaná výjimka |
| `catch :exit`, `Process.exit/2` | supervizní strom a restart semantika |
| `:erlang.binary_to_term/1` | `:erlang.binary_to_term(bin, [:safe])` |
| binární env stringy v `Port.open` | charlisty |

**Nikdy nepřidávej `# ZERO:RESCUE_OK`.** Umlčení kontroly není oprava — oprav rescue typem výjimky.

## Výkon (PERF)

- Žádné dotazy do `Repo` uvnitř `Enum.each/map/reduce/flat_map` — to je N+1. Načti dávkově.
- `Repo.all/1` bez `limit`, `Scrivener` nebo jiné stránkování je vada.
- `Enum.count(x) == 0` → `Enum.empty?/1`; `Enum.count(x) > 0` → `not Enum.empty?/1`.
- `GenServer.call/2` uvnitř `handle_info/2` nebo `handle_cast/2` umí zablokovat vlastní mailbox.

## Procesy

- Každý dlouhoběžící proces patří pod supervizor s vědomě zvolenou restart strategií.
- Stav, jehož ztráta by byla chyba, nesmí žít jen v paměti procesu.
- Preferuj `handle_continue/2` před prací v `init/1` — `init/1` blokuje start supervizoru.
