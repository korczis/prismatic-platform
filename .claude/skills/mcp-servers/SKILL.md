---
name: mcp-servers
description: MCP (Model Context Protocol) hub — životní cyklus Prismatic MCP serveru, diagnostika a klientská integrace na externí MCP servery. Načíst při ladění .mcp.json, MCP service nebo mcp.* mix tasků.
argument-hint: [status|start|stop|health|doctor|logs|load|config]
---

# /mcp-servers — Model Context Protocol Hub

Jednotný vstupní bod pro dvě různé MCP vrstvy v repozitáři. Nahrazuje `mcp-service` (viz archiv);
sloučeno se sesterským skillem, který popisoval širší "14+ MCP servers" ekosystém — ten popis byl
z větší části aspirační a byl zde opraven na ověřený stav.

## Dvě vrstvy MCP v tomto repozitáři

1. **Server vrstva** (`apps/prismatic_mcp`) — Prismatic vystavuje VLASTNÍ nástroje jako MCP
   server, kterému se Claude Code CLI připojuje jako klient. Toto je definováno v `.mcp.json`.
2. **Klientská integrace** (`apps/prismatic_claude`) — Prismatic agenti se sami připojují JAKO
   klient k externím MCP serverům (context7, github, atd.) přes `mix mcp.load`/`mix mcp.config`.

Tyto dvě vrstvy se často pletou v dokumentaci — drž je odděleně.

## Známý problém: `.mcp.json` a worktree workflow

Root `.mcp.json` je soubor, který Claude Code CLI skutečně čte:

```json
{
  "mcpServers": {
    "prismatic": {
      "command": "mix",
      "args": ["mcp.stdio"],
      "cwd": "/Users/korczis/dev/prismatic-platform",
      "env": { "MIX_ENV": "dev", "ELIXIR_ERL_OPTIONS": "+S 4" }
    }
  }
}
```

`cwd` je **natvrdo napsaná absolutní cesta na hlavní checkout** (`prismatic-platform`), ne na
aktuální worktree. Platforma přitom má povinný Git Worktree Operating System workflow (viz kořenový
`CLAUDE.md`), kde netriviální práce běží v `../prismatic-worktrees/<session>/`. Když session běží
z worktree, `mix mcp.stdio` spuštěný přes tento `.mcp.json` se **spustí proti kódu v hlavním
checkoutu, ne proti worktree, ve kterém pracuješ** — tichá desynchronizace mezi tím, co MCP server
vidí, a tím, co editoruješ. Toto NENÍ opraveno; zdokumentuj to uživateli, pokud debuguje
nekonzistence mezi MCP nástroji a lokálními změnami. Oprava (parametrizace `cwd` nebo relativní
cesta) je mimo rozsah tohoto skillu — pouze zaznamenej problém.

Další konfigurace v repu, které NEJSOU tím, co CLI čte: `apps/prismatic_mcp/priv/mcp_servers.json`
(aktuálně `{"servers":{}}` — prázdné) a `apps/prismatic_perimeter_web/.mcp/mcp_servers.json`.

## Subcommand Routing

| Vstup | Vrstva | Reálný ekvivalent |
|-------|--------|--------------------|
| `/mcp-servers status` | server | `mix mcp.status` nebo `mix mcp.service status` |
| `/mcp-servers start`/`stop` | server (macOS launchd) | `mix mcp.service start`/`stop` |
| `/mcp-servers health` | server | `mix prismatic.mcp.doctor` |
| `/mcp-servers logs [n]` | server | `mix mcp.service logs --lines n` |
| `/mcp-servers info` | server | `mix mcp.info` |
| `/mcp-servers load [server]` | klient | `mix mcp.load` |
| `/mcp-servers config` | klient | `mix mcp.config [--validate]` |

---

## SERVER lifecycle (Prismatic jako MCP server)

Skutečné mix tasky:

```bash
mix mcp.stdio                       # stdio transport pro Claude Code (co spouští .mcp.json)
mix mcp.service status|start|stop|restart|health|logs|install|uninstall
mix mcp.status [--json]             # infrastruktura status
mix mcp.info                        # endpoint konfigurace
mix prismatic.mcp.doctor [--json]   # diagnostika: modul loadability, daemon stav, tool registry, .mcp.json přítomnost
mix prismatic.mcp.generate_config
mix prismatic.mcp.install
```

Skripty: `scripts/mcp-service/prismatic-mcp-service.sh` (macOS LaunchAgent management),
`scripts/mcp-service/com.prismatic.mcp-server.plist`.

Alternativa k `mcp.stdio` pro persistentní běh: `mix mcp.daemon`, `mix mcp.serve` (oba v
`apps/prismatic_mcp`).

Health endpoint (pokud Phoenix běží): `curl http://localhost:4000/api/mcp/health`.

---

## CLIENT integrace (Prismatic agenti → externí MCP servery)

```bash
mix mcp.load                        # Načti všechny povolené externí servery
mix mcp.load context7                # Konkrétní server
mix mcp.config --validate
mix mcp.config --enable slack
mix mcp.config --disable linear
mix mcp.auto_integrate               # Auto-integrace do Claude Code / AIAD / dev workflow
mix mcp.cleanup                      # Úklid orphaned client konfigurací
```

Registr externích serverů (`priv/mcp_servers.json`) je aktuálně prázdný — netvrď, že je
nakonfigurováno "14+ MCP serverů", pokud jsi to sám neověřil v aktuálním stavu tohoto souboru.

---

## Rules

- Vždy rozliš server vs. klient vrstvu — sdílejí prefix `mcp.*`, ale řeší opačné směry integrace.
- Při ladění "MCP nevidí moje změny" nejdřív zkontroluj `cwd` v `.mcp.json` proti aktuálnímu
  worktree — to je nejčastější příčina v tomto repozitáři.
- Neuváděj konkrétní počet nakonfigurovaných externích serverů bez ověření
  `apps/prismatic_mcp/priv/mcp_servers.json` v okamžiku dotazu.
