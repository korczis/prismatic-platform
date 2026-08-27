---
name: llm-providers
description: LLM provider hub — volba a diagnostika mezi lokálními providery (Ollama, LM Studio) a OpenRouter gatewayí. Načíst při rozhodování, kterým providerem pustit LLM požadavek, nebo při ladění nákladů/latence.
argument-hint: [status|chat|models|compare|estimate|test] [--provider local|openrouter]
---

# /llm-providers — Local LLM & OpenRouter Hub

Jednotný vstupní bod pro výběr LLM backendu. Nahrazuje dva samostatné skilly: `local-llm`
(Ollama/LM Studio, nulové náklady) a `openrouter` (multi-provider gateway s cloudovými modely).
Volby se doplňují — `local-llm` pro vývoj bez API nákladů, `openrouter` pro srovnání cen/výkonu
napříč cloudovými modely.

## Reálná implementace

Adaptéry v `apps/prismatic_web/lib/prismatic_web/llm/providers/` jsou skutečné, testované moduly:
`ollama_adapter.ex`, `lmstudio_adapter.ex`, `openrouter_adapter.ex`, `openai_adapter.ex`,
`anthropic_adapter.ex`, jednotné přes `behaviour.ex`. Ke každému existuje odpovídající
`*_test.ex`. `openrouter_benchmarks.ex` má vlastní test.

---

## Subcommand Routing

| Vstup | Provider | Akce |
|-------|----------|------|
| `/llm-providers status` | oba | Dostupnost providerů (Ollama/LM Studio/OpenRouter klíč) |
| `/llm-providers chat "prompt"` | local | Chat completion přes lokální provider |
| `/llm-providers models` | oba | Seznam modelů + ceny |
| `/llm-providers compare <a> vs <b>` | openrouter | Srovnání modelů pro daný use case |
| `/llm-providers estimate "text"` | openrouter | Odhad tokenů a ceny |
| `/llm-providers test <model>` | openrouter | Test konektivity |

---

## LOCAL (Ollama / LM Studio)

Nulové API náklady, plná observabilita přes IR/PVM run envelope (unique run ID, latence, token
usage, blackboard evidence logging).

```
/llm-providers status --provider local
/llm-providers chat --profile code_generation "Write a GenServer for rate limiting"
/llm-providers models --provider ollama
```

Profily: `default` (local-first + cloud fallback), `local_only`, `code_generation`
(`qwen2.5-coder:32b`), `reasoning` (`llama3.1:70b`). Bez běžícího Ollama/LM Studio serveru status
vrátí nedostupné — spusť `ollama serve` resp. LM Studio server v Settings → Server → Start.

---

## OPENROUTER

Multi-provider gateway (`OPENROUTER_API_KEY` env var, base URL
`https://openrouter.ai/api/v1`). Reálný adapter: `openrouter_adapter.ex`.

```
/llm-providers models --provider openrouter anthropic
/llm-providers compare anthropic/claude-3.5-sonnet vs openai/gpt-4o
/llm-providers estimate "Analyze this quarterly report..."
/llm-providers test anthropic/claude-3.5-sonnet
```

Bez API klíče `estimate`/`compare` fungují jako lokální kalkulace (token count heuristika), ale
`test`/skutečné volání selže s "OPENROUTER_API_KEY not configured".

---

## Kdy který provider

| Scénář | Provider |
|--------|----------|
| Vývoj/iterace bez nákladů | `local-llm` (`local_only` profil) |
| Srovnání cen napříč cloud modely | `openrouter compare` / `estimate` |
| Produkční workflow s observabilitou přes PVM | `local-llm` (run envelope) nebo `openrouter` dle rozpočtu |
| Nedostupný lokální provider | automatický fallback na cloud, pokud jsou nakonfigurované klíče |

---

## Rules

- Nikdy nepředstírej cenu/latenci jako naměřenou — `compare`/`estimate` jsou kalkulace, ne live
  benchmark, pokud explicitně nespustíš `openrouter_benchmarks.ex`.
- Pro nulové náklady vždy nejdřív zkus `local-llm status` — cloud volání přes OpenRouter stojí
  reálné peníze.
- Toto je volba providera, ne generování IR — pro IR generaci s LLM backendem viz `/ir generate`.
