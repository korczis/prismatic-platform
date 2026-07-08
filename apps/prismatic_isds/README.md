# Prismatic ISDS (`prismatic_isds`) — Integrace s českými datovými schránkami

[![Elixir](https://img.shields.io/badge/Elixir-1.17+-purple.svg)](https://elixir-lang.org/)
[![OTP](https://img.shields.io/badge/OTP-27+-blue.svg)](https://www.erlang.org/)
[![Status](https://img.shields.io/badge/Status-production-green.svg)]()
[![Domain](https://img.shields.io/badge/Domain-OSINT_Czech-blue.svg)]()

## 🇨🇿 Manažerské shrnutí

`prismatic_isds` je produkční Elixir SOAP klient pro **Informační systém datových schránek (ISDS)** — oficiální e-government systém České republiky pro elektronickou komunikaci se státní správou. Modul přináší autentizovaný přístup ke všem klíčovým ISDS operacím a integruje datové schránky jako prvotřídní zdroj do OSINT a Due Diligence pipeline platformy.

**Pokrytí ISDS operací:**

- **Vyhledávání datových schránek** (`find_data_box`) — podle jména, IČO, typu (FO / PFO / PO / OVM), full-text vyhledávání (`isds_search`).
- **Ověření datové schránky** (`check_data_box`) — kontrola existence, statusu, oprávnění.
- **Práce se zprávami** — odeslání (`send_message`) s přílohami, příjem (`list_received`, `download_message`), podepsané PKCS#7 verze (`download_signed_message`), envelope-only metadata, zjištění autora.
- **Tracking doručení** (`get_delivery_info`) — kompletní timeline událostí: `:sent` → `:delivered` → `:read` → `:downloaded`.
- **Owner info** — detailní údaje o vlastníkovi schránky (rodné údaje, registrační údaje právnické osoby, adresa).

**Integrace na platformu:**

- ISDS jako OSINT adapter v `prismatic_osint_sources` (Czech adapter set, 47+ adapterů).
- ISDS jako DD source v `prismatic_dd` — automatické načítání entit z metadat schránek pro due diligence.
- Doplňuje `prismatic_osint_czech_legal` (rejstříky, soudy).

**Architektura:** SOAP přes `req` (HTTP) + `sweet_xml` (parsing), authentizace user/pass nebo certifikátem, telemetrie přes `:telemetry`, GDPR-aware zpracování osobních dat. Test mode i production endpoint, mockovatelné přes `Mox` (100 % coverage cíl). Credentials výhradně přes ENV (SEAL compliant), TLS 1.2+ enforced.

**Stav:** production. Verze 1.0.0.

---

## Original English content

## Abstract

`prismatic_isds` provides a comprehensive Elixir SOAP client for the Czech Republic's **Informacni system datovych schranek (ISDS)** -- the official electronic data box system for government communication. It enables sending/receiving data messages, searching and verifying data boxes, and accessing owner information through authenticated SOAP web services. The module integrates with the Prismatic Platform's OSINT and due diligence pipelines for automated government data access.

---

## 1. Architecture & Design

### 1.1 System Composition

```
PrismaticIsds (Facade)
  |-- Operations/
  |   |-- System     -- connectivity testing (ping/dummy_operation)
  |   |-- Messages   -- send, receive, download, delivery info
  |   |-- Search     -- find_data_box, check_data_box, full-text search
  |   |-- Info       -- owner info, user info, password info
  |-- Soap/
  |   |-- Client     -- SOAP HTTP client (Req-based)
  |   |-- Envelope   -- SOAP envelope construction
  |   |-- Parser     -- XML response parsing (SweetXml)
  |   |-- Namespaces -- ISDS WSDL namespace constants
  |   |-- Fault      -- SOAP fault error handling
  |-- Types/
  |   |-- DataBox    -- data box metadata struct
  |   |-- Message    -- message content + metadata
  |   |-- Attachment -- file attachment handling
  |   |-- DeliveryInfo -- delivery status tracking
  |   |-- OwnerInfo  -- data box owner details
  |   |-- Error      -- typed error classification
  |-- Config         -- environment-based configuration
  |-- Telemetry      -- observability integration
```

### 1.2 Key Modules

| Module | Purpose |
|--------|---------|
| `PrismaticIsds` | Main facade -- all public API functions |
| `PrismaticIsds.Operations.Messages` | Send, receive, download messages and attachments |
| `PrismaticIsds.Operations.Search` | Data box discovery by name, ICO, type, full-text |
| `PrismaticIsds.Operations.Info` | Owner info, user info, password expiration |
| `PrismaticIsds.Operations.System` | Connectivity testing and health checks |
| `PrismaticIsds.Soap.Client` | HTTP SOAP client with authentication |
| `PrismaticIsds.Soap.Parser` | XML response parsing via SweetXml |
| `PrismaticIsds.Soap.Envelope` | SOAP request envelope construction |
| `PrismaticIsds.Soap.Fault` | SOAP fault error processing |
| `PrismaticIsds.Types.*` | Typed structs for all ISDS data structures |
| `PrismaticIsds.Config` | Environment-based configuration management |
| `PrismaticIsds.Telemetry` | Metrics and event instrumentation |

---

## 2. Usage

### 2.1 Configuration

Set environment variables (typically in `.envrc.local`):

```bash
export ISDS_USERNAME="your_username"
export ISDS_PASSWORD="your_password"
export ISDS_ENVIRONMENT="test"  # or "production"
```

### 2.2 Quick Start

```elixir
# Test connectivity
PrismaticIsds.ping()

# Get owner info for authenticated data box
{:ok, owner} = PrismaticIsds.get_owner_info()

# List received messages (last 30 days)
{:ok, messages} = PrismaticIsds.list_received()

# Download a complete message with attachments
{:ok, message} = PrismaticIsds.download_message("12345678")

# Send a message with attachment
attachment = PrismaticIsds.Types.Attachment.from_binary("doc.pdf", "application/pdf", content)
{:ok, msg_id} = PrismaticIsds.send_message("abc1234", "Subject", [attachment])

# Search for a data box
{:ok, boxes} = PrismaticIsds.find_data_box(name: "Ministerstvo", type: "OVM")

# Check data box status
{:ok, info} = PrismaticIsds.check_data_box("abc1234")

# Full-text search
{:ok, results} = PrismaticIsds.isds_search("Praha finance")
```

### 2.3 Message Operations

```elixir
# List sent messages
{:ok, sent} = PrismaticIsds.list_sent(from: ~D[2026-01-01], to: ~D[2026-03-01])

# Get signed message (PKCS#7 with ISDS signature)
{:ok, signed} = PrismaticIsds.download_signed_message("12345678")

# Mark message as downloaded
:ok = PrismaticIsds.mark_as_downloaded("12345678")

# Get delivery confirmation
{:ok, delivery} = PrismaticIsds.get_delivery_info("12345678")

# Get message envelope (metadata only)
{:ok, envelope} = PrismaticIsds.get_message_envelope("12345678")

# Get message author
{:ok, author} = PrismaticIsds.get_message_author("12345678")
```

---

## 3. Platform Integration

- **[Prismatic OSINT Czech Legal (`prismatic_osint_czech_legal`)](../prismatic_osint_czech_legal/README.md)**: Czech legal system integration -- ISDS complements court/registry data
- **[Prismatic OSINT Sources (`prismatic_osint_sources`)](../prismatic_osint_sources/README.md)**: ISDS as an OSINT source adapter for automated intelligence gathering
- **[Prismatic DD (`prismatic_dd`)](../prismatic_dd/README.md)**: Due diligence entity loading from ISDS data box metadata
- **[Prismatic Core (`prismatic_core`)](../prismatic_core/README.md)**: Core platform utilities
- **[Apps Overview](../README.md)**: Full umbrella application directory

---

## 4. ISDS Data Types

### Data Box Types

| Type Code | Description |
|-----------|-------------|
| `FO` | Physical person (fyzicka osoba) |
| `PFO` | Sole proprietor (podnikajici fyzicka osoba) |
| `PO` | Legal entity (pravnicka osoba) |
| `OVM` | Government authority (organ verejne moci) |

### Message Delivery Statuses

| Status | Description |
|--------|-------------|
| `:sent` | Message sent to ISDS |
| `:delivered` | Delivered to recipient data box |
| `:read` | Opened by recipient |
| `:downloaded` | Downloaded by recipient |

---

## 5. Dependencies

| Dependency | Purpose |
|------------|---------|
| `req` ~> 0.5 | HTTP client for SOAP requests |
| `sweet_xml` ~> 0.7 | XML parsing for SOAP responses |
| `jason` ~> 1.4 | JSON encoding/decoding |
| `telemetry` ~> 1.2 | Metrics and observability |

---

## 6. Testing

```bash
cd apps/prismatic_isds
mix test
mix test --cover
```

Test coverage enforced at 100% via ExCoveralls. SOAP responses are mocked with `Mox` for deterministic testing.

---

## 7. Security & Compliance

- **Credentials via env vars** -- no hardcoded secrets (SEAL compliant)
- **TLS enforced** for all SOAP communication
- **GDPR-aware** -- personal data handling follows Czech data protection regulations
- **Audit trail** -- all ISDS operations instrumented via telemetry

---

## References

- [ISDS Official Portal](https://www.mojedatovaschranka.cz/)
- [ISDS Documentation (Czech)](https://info.mojedatovaschranka.cz/)
- **[Back to Apps Overview](../README.md)**

---

## Connect & Contribute

**Created by [Tomas Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

## Source Layout

Auto-scaffolded navigation to source folders:

- [`lib/`](./lib/README.md) — see for module/test layout
- [`test/`](./test/README.md) — see for module/test layout

## Related Applications

### Used By

Apps that depend on this one:

- [`prismatic_dd`](../prismatic_dd/README.md)


## Platform Documentation

Cross-cutting platform documentation and registries:

- [`CLAUDE.md`](../../CLAUDE.md) — Platform navigation hub (19-pillar doctrine, intelligent task routing)
- [`AGENTS.md`](../../AGENTS.md) — Agent ecosystem hub (552 agents, command patterns)
- [`.claude/AGENT_REGISTRY.md`](../../.claude/AGENT_REGISTRY.md) — Searchable agent catalog
- [`.claude/COMMAND_REGISTRY.md`](../../.claude/COMMAND_REGISTRY.md) — 228 AIAD commands + mix tasks
- [`.aiad/policies/`](../../.aiad/policies/) — Doctrine policies (RDME, NLLB, ZERO, SEAL, etc.)

<!-- RDME:MODULE-INDEX (auto-generated, do not edit) -->
## Module Index

- `PrismaticIsds`
- `PrismaticIsds.Application`
- `PrismaticIsds.Config`
- `PrismaticIsds.Operations.Info`
- `PrismaticIsds.Operations.Messages`
- `PrismaticIsds.Operations.Search`
- `PrismaticIsds.Operations.System`
- `PrismaticIsds.Soap.Client`
- `PrismaticIsds.Soap.Envelope`
- `PrismaticIsds.Soap.Fault`
- `PrismaticIsds.Soap.Namespaces`
- `PrismaticIsds.Soap.Parser`
- `PrismaticIsds.Telemetry`
- `PrismaticIsds.Types.Attachment`
- `PrismaticIsds.Types.DataBox`
- `PrismaticIsds.Types.DeliveryInfo`
- `PrismaticIsds.Types.Error`
- `PrismaticIsds.Types.Message`
- `PrismaticIsds.Types.OwnerInfo`
<!-- /RDME:MODULE-INDEX -->
