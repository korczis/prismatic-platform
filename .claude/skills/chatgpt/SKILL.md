---
name: chatgpt
description: ChatGPT integration hub — balení repozitáře do archivu, konzultace, chat a synchronizace se ChatGPT/OpenAI ekosystémem. Načíst při přípravě kontextu pro externí LLM konzultaci nebo při ladění chatgpt.* mix tasků.
argument-hint: [consult|pack|sync|chat|status] "otázka nebo téma"
---

# /chatgpt — ChatGPT Integration Hub

Jednotný vstupní bod pro čtyři samostatné skilly (`chatgpt-consult`, `chatgpt-pack`,
`chatgpt-sync`, `chatgpt-workflow`) plus reálné mix tasky, které se s nimi překrývají. Účel:
zabalit relevantní kontext repozitáře a poslat ho na konzultaci do externího ChatGPT/OpenAI,
nebo udržovat OpenAI Assistant synchronizovaný s aktuálním stavem platformy.

## Co je reálné

Skutečné, spustitelné mix tasky v `apps/prismatic/lib/mix/tasks/`:

| Task | Účel |
|------|------|
| `mix chatgpt.chat "prompt"` | Interaktivní CLI chat s ChatGPT (`--model`, `--interactive`) |
| `mix chatgpt.status [--history] [--json]` | Stav a historie synchronizace |
| `mix chatgpt.sync [--method assistants\|s3\|all]` | Sync archivu do OpenAI Assistants API / S3 |
| `mix context.chatgpt [--output name.zip] [--max-size 50MB]` | Kontext balíček (dokumentace + zdroje) |
| `mix pack.chatgpt [--upload] [--quality] [--manifest]` | Archiv optimalizovaný pro 512MB limit, volitelný upload přes `OPENAI_API_KEY` |

Skutečné shell skripty: `scripts/pack-sources.sh` (v6, kanonický packer — nahradil starší v3/v5
varianty, generuje audit-grade JSON manifest) a `scripts/chatgpt-project-sync.sh` (tři metody s
fallbackem: OpenAI Assistants API → Playwright automatizace UI → S3 backup).

GitLab CI integrace existuje: `.gitlab-ci/chatgpt-sync.yml` spouští sync na merge do main (pokud
je nastavený `OPENAI_API_KEY` jako CI proměnná).

**Co je aspirační**: podrobné `command-spec` bloky v původních skillech (parametry jako
`gitlab-milestone`, `session-tracking`, agenti `chatgpt-elixir-architect`,
`chatgpt-workflow-orchestrator`, automatická extrakce action items do GitLab issues s
prioritizací) popisují plánovanou orchestraci nad těmito nástroji, ne ověřený běžící kód — v
`apps/prismatic/lib` nebyla nalezena odpovídající implementace bridge modulu. Traktuj tyto části
jako návrh, ne hotovou funkci, dokud nenajdeš odpovídající modul.

## Subcommand Routing

| Vstup | Skutečná akce |
|-------|----------------|
| `/chatgpt pack [--mode fast\|full]` | `mix pack.chatgpt` nebo `scripts/pack-sources.sh` |
| `/chatgpt sync [--method ...]` | `mix chatgpt.sync` |
| `/chatgpt status` | `mix chatgpt.status --history` |
| `/chatgpt chat "otázka"` | `mix chatgpt.chat "otázka"` |
| `/chatgpt consult "otázka"` | Zabal kontext (`pack`) + `chat` s tématem jako promptem |

---

## PACK

```bash
mix pack.chatgpt --quality --manifest
mix pack.chatgpt --upload          # vyžaduje OPENAI_API_KEY
mix context.chatgpt --max-size 50MB
scripts/pack-sources.sh --snapshot --ci
```

Cíl velikosti je 512MB limit ChatGPT uploadu. `pack-sources.sh` je jediný zdroj pravdy pro balení
— vylučuje `_build`/`deps`/`node_modules`/minifikovaný vendor JS, generuje manifest s exclusion
telemetrií.

---

## SYNC

```bash
mix chatgpt.sync                    # auto-detekce metody
mix chatgpt.sync --method assistants
mix chatgpt.sync --method s3
./scripts/chatgpt-project-sync.sh --method all --notify
```

Priorita metod: OpenAI Assistants API → Playwright UI automatizace → S3 backup. Bez
`OPENAI_API_KEY` selže metoda `assistants`, spadne na `s3` (pokud je `AWS_S3_BUCKET`
nakonfigurovaný).

---

## STATUS

```bash
mix chatgpt.status --history --json
```

---

## CHAT / CONSULT

```bash
mix chatgpt.chat "Explain GenServer in Elixir"
mix chatgpt.chat --model gpt-4o-mini --interactive
```

Pro plnou konzultaci (kontext + otázka) nejdřív spusť `pack`, pak výsledný archiv/kontext předej
jako součást promptu do `chat`. Toto je manuální kompozice dvou reálných tasků, ne samostatný
orchestrovaný `consult` mix task.

---

## Rules

- Před uploadem ověř `OPENAI_API_KEY` (`chatgpt.status`) — bez klíče `sync`/`pack --upload`
  selžou tichým fallbackem nebo chybou.
- Nikdy neprezentuj GitLab issue auto-tvorbu z konzultace jako hotovou — ověř existenci bridge
  modulu, než to slíbíš uživateli.
- `pack-sources.sh` je kanonický — nepoužívej ani nezmiňuj starší `pack-sources-v3.sh`/`-v5.sh`.
