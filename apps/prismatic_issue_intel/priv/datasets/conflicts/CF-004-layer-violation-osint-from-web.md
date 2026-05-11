# CF-004 — Architecture drift: PrismaticWeb directly calls private OSINT module

> 🇨🇿 **Manažerské shrnutí**: `PrismaticWeb.OsintLive` přímo volá `Prismatic.OSINT.AdapterRegistry.lookup/1` místo veřejného API. Vrstvový violation — Web nesmí volat privátní submoduly OSINT app.

**ID**: CF-004
**Source**: synthetic, pattern matches common umbrella-app drift
**Drift type**: layer boundary violation
**Severity**: medium

---

## Drift

```elixir
# apps/prismatic_web/lib/prismatic_web/live/osint_live.ex
defmodule PrismaticWeb.OsintLive do
  def mount(_, _, socket) do
    # WRONG: reaching into internal OSINT module
    adapters = Prismatic.OSINT.AdapterRegistry.lookup(:all)
    {:ok, assign(socket, :adapters, adapters)}
  end
end
```

## What's broken

* `PrismaticWeb` depends on internal structure of `:prismatic_osint`
* If `AdapterRegistry` is renamed / split, Web breaks silently
* Public API of `:prismatic_osint` is `Prismatic.OSINT.adapters/0` — bypassed
* Umbrella dependency graph shows direct Web → OSINT.* coupling

## Detection

```bash
$ mix xref graph --source apps/prismatic_web --filter "Prismatic.OSINT."
PrismaticWeb.OsintLive → Prismatic.OSINT.AdapterRegistry  # leakage
```

## Root cause

Developer needed list of adapters; auto-complete suggested
`AdapterRegistry.lookup/1`; no doctrine warning flagged the cross-app
private call.

## Recommended isolation

1. Use public API:
   ```elixir
   adapters = Prismatic.OSINT.adapters()  # public function
   ```
2. If public API is missing the needed shape, ADD it:
   ```elixir
   # apps/prismatic_osint/lib/prismatic_osint.ex
   @doc "Public registry of all OSINT adapters."
   @spec adapters() :: [Prismatic.OSINT.Adapter.t()]
   def adapters, do: AdapterRegistry.lookup(:all)
   ```
3. Add `mix boundary.check` linting rule for `PrismaticWeb` → `Prismatic.OSINT.*`
4. Add doctrine test:
   ```elixir
   test "PrismaticWeb does not reach into Prismatic.OSINT.* internals" do
     refs = MixXref.graph(source: "apps/prismatic_web")
     leakage = Enum.filter(refs, &(&1.target =~ ~r/Prismatic\.OSINT\.\w/))
     assert leakage == []
   end
   ```

## Lessons for ChangeClassifier

* `affected_modules` spanning multiple umbrella apps should trigger
  `architecture_quality: low` unless all calls go through public APIs
* The `:nwb` (No Way Back) pillar could be extended to require public-API
  use for cross-app calls
* `xref_graph_breach: true` flag could be added to Issue schema
