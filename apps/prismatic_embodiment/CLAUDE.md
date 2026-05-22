# PrismaticEmbodiment — Development Instructions

## Přehled

Aplikace spravuje persistenci identity avatarů a detekci tónového driftu ve střední vrstvě platformy Prismatic.

## Mandatorní Doktrína

| Pilíř | Status | Poznámka |
|-------|--------|----------|
| CZE | Povinný | Česká dokumentace + anglické identifikátory |
| NWB | Povinný | Bez dočasných workaroundů |
| ZERO | Povinný | Nula běhových chyb |
| PERF | Povinný | Sub-milisekundové cache lookups |
| SEAL | Povinný | Bezpečnost sessionů |
| TACH | Povinný | Téměř 100% test coverage |

## Anti-patterns

- ❌ Bez `rescue` bez konkrétního exception typu
- ❌ Bez závislosti na `prismatic` (není povoleno)
- ❌ ETS tabulky bez :public flagu
- ❌ Float sloupce bez explicitního `NOT NULL` v migraci
- ❌ PubSub event bez topic scope

## Spuštění

```bash
# Kompilace s warnings-as-errors
mix compile --warnings-as-errors --force

# Všechny testy
mix test apps/prismatic_embodiment/test

# Jednotkové testy (bez integrací)
mix test apps/prismatic_embodiment/test --only unit

# Specifický test file
mix test apps/prismatic_embodiment/test/prismatic/embodiment/persona_signature_test.exs

# S pokrytím
mix test apps/prismatic_embodiment/test --cover

# Credo lint
mix credo apps/prismatic_embodiment
```

## Strukturální Pravidla

### Migrations

- `field :occurred_at, :utc_datetime_usec` — vždy časová razítka v UTC
- Vždy `null: false` pro povinné sloupce
- Index na `(avatar_id, status)` pro częstém querying

### ETS Tables

```elixir
:ets.new(:table_name, [:bag, :public, :named_table])
```

- `:bag` pro multi-value per key
- `:public` pro čitelnost z jiných procesů
- `:named_table` pro snadné jméno-based lookup

### GenServers

```elixir
# Vždy via-tuple pro Registry-based discovery
def start_link(avatar_id) do
  GenServer.start_link(__MODULE__, avatar_id, name: via_tuple(avatar_id))
end

defp via_tuple(avatar_id) do
  {:via, Registry, {PrismaticEmbodiment.Registry, avatar_id}}
end
```

### Telemetry

```elixir
:telemetry.execute(
  [:prismatic, :embodiment, :identity, :drift_detected],
  %{magnitude: magnitude},
  %{avatar_id: avatar_id, method: method}
)
```

## Soubor Struktura

```
lib/prismatic/embodiment/
├── application.ex                              # OTP start
├── embodiment.ex                               # Root modul
├── persona_signature.ex                        # Ecto schema
├── persona_cache.ex                            # ETS cache
├── avatar_identity.ex                          # Entita
├── avatar_episodic_event.ex                    # Event log
└── identity_invariant_engine/
    ├── identity_invariant_engine.ex            # Supervisor
    ├── persona_drift_detector.ex               # Drift GenServer
    ├── persona_rollback_manager.ex             # Rollback GenServer
    └── stability_monitor.ex                    # Stability GenServer

test/prismatic/embodiment/
├── persona_signature_test.exs
├── persona_cache_test.exs
└── avatar_identity_test.exs
```

## Příkazy pro Validaci

```bash
# Kompletní validace
mix compile --warnings-as-errors
mix credo
mix test apps/prismatic_embodiment/test
mix check.precommit

# Dialyzer (typ analýza)
mix dialyzer
```

## Constraint & Dependencies

- Bez přímého přístupu do `app_ai_evo_monitor` — pouze přes public API (DriftDetector.detect/2)
- Telemetry eventy vždy s `avatar_id` meta
- ETS cleanup přes periodický `clear_expired/0` (viz PersonaCache)

## Poznámky

- Registry-based supervisor pro per-avatar isolation
- PubSub topic pattern: `"avatar:#{avatar_id}"` pro intra-avatar events
- Changelog: Všechny significantní změny zaznamenat v CHANGELOG.md (TBD)
