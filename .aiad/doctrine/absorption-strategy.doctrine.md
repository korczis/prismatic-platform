# Absorption Strategy Doctrine

**Version**: 1.0.0
**Principle**: ABSORB > ADAPT > WRAP
**Status**: CANONICAL

---

## Core Philosophy

```
ABSORB:  Vzít kód/pattern přímo, integrovat nativně
ADAPT:   Modifikovat pro nový kontext, zachovat esenci
WRAP:    Pouze jako poslední instance (external deps)

Priority: ABSORB (90%) > ADAPT (9%) > WRAP (1%)
```

**Proč absorpce?**
- Zero runtime overhead
- Full control
- Native integration
- No version conflicts
- Knowledge transfer (nejen kód, ale i porozumění)

---

## HIGH-VALUE ABSORPTION CANDIDATES

### Tier 1: Direct Absorption (Elixir → Prismatic)

| Repo | Domain | Absorb What |
|------|--------|-------------|
| `casbin-ex` | Authorization | ACL/RBAC/ABAC engine → `prismatic_auth` |
| `paper_trail` | Audit | Change tracking → `prismatic_audit` |
| `flame_on` | Performance | Flame graphs → LiveDashboard integration |
| `chroxy` | Automation | Chrome pooling → `prismatic_crawler` |
| `playwright-elixir` | Testing | Browser automation → E2E testing |
| `el-magico-cache` | Storage | Cache patterns → `prismatic_cache` |
| `rustler_mix` | NIFs | Rust NIF patterns → `prismatic_nifs` |
| `phoenix_pubsub_rabbitmq` | Messaging | RabbitMQ patterns → event system |

### Tier 2: Pattern Absorption (Non-Elixir → Elixir Port)

| Repo | Language | Pattern | Target |
|------|----------|---------|--------|
| `foremost` | C | Data carving signatures | `prismatic_forensics` |
| `libnids` | C | IP defrag, TCP assembly | `prismatic_network` |
| `json2csv` | Ruby | Transformation DSL | `prismatic_transform` |
| `csv2psql` | Ruby | Batch import patterns | `prismatic_import` |
| `maze-rs` | Rust | Algorithm patterns | Graph algorithms |

### Tier 3: Knowledge Absorption (Learn, Don't Copy)

| Repo | Learn |
|------|-------|
| `upx` | Executable packing techniques |
| `osmocom-bb` | GSM protocol understanding |
| `libnet` | Packet construction patterns |
| `ucl` | Compression algorithms |

---

## ABSORPTION WORKFLOW

### Phase 1: Analyze
```elixir
# 1. Clone and study
git clone [repo]

# 2. Identify core patterns
- What problem does it solve?
- What's the minimal essence?
- What's the bloat?

# 3. Extract patterns, not code
- Algorithms
- Data structures
- State machines
- Error handling
```

### Phase 2: Synthesize
```elixir
# 1. Rewrite in idiomatic Elixir
# 2. Use Prismatic conventions
# 3. Integrate with existing systems
# 4. Add typespec + dialyzer
# 5. Add tests
```

### Phase 3: Validate
```elixir
# 1. Compare behavior with original
# 2. Benchmark performance
# 3. Verify edge cases
# 4. Document differences
```

---

## CONCRETE ABSORPTION TARGETS

### 1. casbin-ex → PrismaticAuth

**Original**: ACL/RBAC/ABAC authorization
**Absorb**: Policy engine, model parsing, enforcement

```elixir
# Original pattern
Casbin.enforce(enforcer, ["alice", "data1", "read"])

# Absorbed into Prismatic
Prismatic.Auth.can?(user, :read, resource)
# Internally uses absorbed Casbin logic
```

### 2. paper_trail → PrismaticAudit

**Original**: Ecto change tracking
**Absorb**: Changeset interception, version storage

```elixir
# Original pattern
PaperTrail.insert(changeset)

# Absorbed into Prismatic
Prismatic.Repo.insert(changeset, audit: true)
# Automatic versioning via absorbed patterns
```

### 3. flame_on → PrismaticDashboard

**Original**: Flame graph LiveView component
**Absorb**: Visualization logic, data collection

```elixir
# Direct integration into existing dashboard
# No wrapper, native component
```

### 4. foremost → PrismaticForensics

**Original**: C data carving tool
**Absorb**: File signature patterns, carving algorithm

```elixir
defmodule Prismatic.Forensics.Carver do
  # Absorbed from foremost:
  # - File type signatures (magic bytes)
  # - Carving state machine
  # - Recovery strategies

  @signatures %{
    jpeg: {<<0xFF, 0xD8, 0xFF>>, <<0xFF, 0xD9>>},
    png: {<<0x89, "PNG">>, <<0x49, 0x45, 0x4E, 0x44>>},
    pdf: {<<"%PDF">>, <<"%%EOF">>}
  }
end
```

### 5. json2csv + csv2psql → PrismaticTransform

**Original**: Ruby data transformation tools
**Absorb**: Transformation DSL, streaming patterns

```elixir
defmodule Prismatic.Transform do
  # Absorbed patterns:
  # - Streaming transformation
  # - Schema inference
  # - Type coercion
  # - Batch operations
end
```

---

## GIST ABSORPTION

### High-Value Gists for Absorption

| Gist Type | Count | Absorb |
|-----------|-------|--------|
| Markdown | 43 | Documentation patterns |
| JavaScript | 21 | Frontend utilities |
| Ruby | 9 | Script patterns |
| Shell | 8 | Automation scripts |
| SQL | 4 | Query patterns |

**Strategy**: Mine gists for:
- Reusable code snippets
- Configuration patterns
- Script templates
- Documentation examples

---

## ANTI-PATTERNS (What NOT to do)

### ❌ Don't Wrap
```elixir
# BAD: Wrapping external library
defmodule MyWrapper do
  def do_thing(args) do
    ExternalLib.do_thing(args)
  end
end
```

### ❌ Don't Copy-Paste Without Understanding
```elixir
# BAD: Blind copy
# "I don't know what this does but it works"
```

### ❌ Don't Keep Unused Code
```elixir
# BAD: "Maybe we'll need this later"
# If not used now, delete it
```

---

## SUCCESS CRITERIA

Absorption is successful when:

1. **No external dependency** - Code lives in Prismatic
2. **Native integration** - Uses Prismatic patterns
3. **Full understanding** - Team knows how it works
4. **Tested** - Comprehensive test coverage
5. **Documented** - Clear documentation
6. **Performant** - Equal or better than original

---

## IMPLEMENTATION PRIORITY

### Week 1
- [ ] casbin-ex → PrismaticAuth
- [ ] paper_trail → PrismaticAudit

### Week 2
- [ ] flame_on → PrismaticDashboard
- [ ] chroxy patterns → prismatic_crawler

### Week 3
- [ ] foremost signatures → PrismaticForensics
- [ ] json2csv patterns → PrismaticTransform

### Ongoing
- [ ] Gist mining for patterns
- [ ] Algorithm absorption from Rust repos

---

## CANONICAL STATEMENT

> *We don't wrap. We absorb.*
> *We don't depend. We internalize.*
> *We don't copy. We understand and rewrite.*

**External dependencies are technical debt.**
**Absorbed knowledge is permanent value.**

---

**Version**: 1.0.0
**Created**: 2025-12-15
**Author**: Claude (Anthropic)

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
