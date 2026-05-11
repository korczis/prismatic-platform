# CF-003 — Architecture drift: orphan GenServer outside supervisor tree

> 🇨🇿 **Manažerské shrnutí**: `Prismatic.OSINT.AdapterRegistry` startuje GenServer mimo supervision tree, což porušuje OTP doktrínu a způsobuje silent leakage při hot-reload. Architectural drift detected.

**ID**: CF-003
**Source**: synthetic, pattern matches real archer-supreme cleanup mission
**Drift type**: supervision tree violation (layer boundary)
**Severity**: high

---

## Drift

```elixir
# apps/prismatic_osint/lib/prismatic_osint/adapter_registry.ex
def start_link(opts \\ []) do
  GenServer.start_link(__MODULE__, opts)  # NOT under any supervisor
end

# called from:
# apps/prismatic_osint/lib/prismatic_osint.ex
def init_registry, do: AdapterRegistry.start_link()  # fire-and-forget
```

## What's broken

* GenServer not in `Prismatic.OSINT.Supervisor` children list
* No restart strategy on crash
* On `:application.stop(:prismatic_osint)`, this process leaks
* Hot-reload doesn't pick up code changes (process keeps old version)

## Detection

```bash
$ mix supervisor.tree :prismatic_osint
Prismatic.OSINT.Supervisor
├── Prismatic.OSINT.Foo
└── Prismatic.OSINT.Bar

# AdapterRegistry NOT in tree
$ ps aux | grep beam | xargs lsof | grep adapter_registry
... orphan process visible
```

## Root cause

Module was added 8 months ago during a feature push; supervisor add was
forgotten. CI tests passed because the process started during test setup
and was never explicitly killed.

## Recommended isolation

1. Add `AdapterRegistry` to `Prismatic.OSINT.Supervisor` children:
   ```elixir
   children = [
     Prismatic.OSINT.AdapterRegistry,
     # ... others
   ]
   ```
2. Remove `init_registry/0` and its caller
3. Add `child_spec/1` to `AdapterRegistry`
4. Add supervision-tree test asserting all GenServers are supervised:
   ```elixir
   test "all OSINT GenServers are supervised" do
     supervised = Prismatic.OSINT.Supervisor |> Supervisor.which_children() |> ...
     orphans = find_genservers(:prismatic_osint) -- supervised
     assert orphans == []
   end
   ```

## Lessons for ChangeClassifier

* Issues that touch GenServer start_link/init should auto-flag for
  supervision-tree validation
* `architecture_quality: low` should be returned when an issue's
  affected_modules include a `GenServer` not in a supervisor
* The `:zero` doctrine pillar should be tightened to include
  unsupervised-process scan
