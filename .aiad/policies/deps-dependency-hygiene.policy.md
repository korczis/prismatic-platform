# DEPS — Doktrína hygieny závislostí (Dependency Engineering Protection Standard)

**Policy ID**: DEPS-DEPENDENCY-HYGIENE
**Verze**: 1.1.0 (CZE bilingual upgrade 2026-04-28)
**Autorita**: ARCHER SUPREME (COSMIC CLEARANCE)
**Vynucování**: POVINNÉ — pre-commit hook `.githooks/pre-commit.d/28-deps-enforcement`
**Status**: AKTIVNÍ

---

## 🇨🇿 Manažerské shrnutí

DEPS pilíř (Dependency Engineering Protection Standard) chrání platformu před tichým rozkladem skrz nedisciplinovanou správu externích knihoven. Každá závislost v `mix.exs` je technicky dluh — kód, který nemáte pod kontrolou, ale za jehož bezpečnost a stabilitu nesete plnou odpovědnost. DEPS proto zavádí pět konkrétních pravidel, která brání nejčastějším patologickým vzorům v Elixir projektech.

**OVERRIDE** kontrola blokuje použití `override: true` bez zdůvodnění. `override: true` je nukleární zbraň, která potlačuje konflikt verzí mezi závislostmi — jeho neuvážené použití maskuje skutečné nekompatibility a vede k tichým bugům v produkci. Každý override musí mít komentář vysvětlující, proč je nutný a kdy ho lze odstranit. **GIT_UNSTABLE** kontrola zakazuje závislosti směřující na `main` nebo `master` git branch — taková závislost se může změnit kdykoli, čímž rozbije reprodukovatelnost buildu. Vyžaduje se buď konkrétní commit hash, nebo pojmenovaný tag. **PATH_DEP** kontrola odmítá path dependencies mimo umbrella strukturu, protože ty činí build nepřenositelný napříč prostředími.

**NO_VERSION** kontrola vynucuje explicitní version constraint (např. `~> 1.0`, `>= 2.0`) u každé Hex závislosti. Bez constraints `mix deps.get` může stáhnout libovolnou novější verzi, což otevírá cestu supply-chain útokům i tichým breaking changes. **RUNTIME_DEV_DEP** kontrola vyžaduje, aby vývojové závislosti (Credo, Dialyxir, ExDoc) měly `runtime: false` — jinak se zbytečně přibalí do produkčního release a zvětší attack surface.

V Prismatic Platformě s 92 umbrella aplikacemi a stovkami sdílených závislostí by bez DEPS pilíře docházelo k „dependency drift“ — postupnému rozcházení verzí napříč apps, což vede k peklu při buildu i při auditu bezpečnostních zranitelností. DEPS je aktivován pouze tehdy, když staging area obsahuje změny v `mix.exs` nebo `mix.lock`, takže nepřidává overhead při běžném vývoji. Vyhláška NWB (No Way Back) zde znamená: jakmile je závislost správně připnutá, zůstává tak, dokud explicitně neproběhne audit a upgrade.

---

## Original English specification

## Purpose

Enforce dependency hygiene: no overrides without justification, no unstable git branches, proper version constraints, and correct runtime/compile separation.

## Checks

| # | Check | Pattern Detected | Risk |
|---|-------|-----------------|------|
| 1 | **OVERRIDE** | `override: true` without justification | Dependency conflict masking |
| 2 | **GIT_UNSTABLE** | Git dep pointing to main/master | Unpinned dependency |
| 3 | **PATH_DEP** | Non-umbrella path dependency | Non-portable build |
| 4 | **NO_VERSION** | Dependency without version constraint | Unbounded updates |
| 5 | **RUNTIME_DEV_DEP** | Dev dep without `runtime: false` | Bloated production release |

## Scope

Only triggers when `mix.exs` or `mix.lock` files are staged.

## Compliance Markers

```elixir
# DEPS:OVERRIDE_OK    - Allow override: true with reason
# DEPS:GIT_BRANCH_OK  - Allow git main/master (actively developed)
# DEPS:PATH_OK        - Allow non-umbrella path dep
# DEPS:NO_VERSION_OK  - Allow versionless dep
# DEPS:RUNTIME_OK     - Allow dev dep without runtime: false
```

## Integration

```bash
just validate-deps    # Run DEPS validation
```
