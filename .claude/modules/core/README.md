# Modul Core — Centrální platforma (Core Platform Module)

[Parent](../README.md)

## 🇨🇿 Manažerské shrnutí

Tento modul tvoří **vstupní bránu Tier-1** v hierarchické modulární architektuře Prismatic Platform. Jedná se o první modul, který se načítá v každé relaci, protože dokumentuje aktuální stav platformy, klíčové statistiky a referenční metriky pro všechny ostatní moduly. Bez znalosti centrální platformy nelze správně interpretovat ani specializované doménové moduly, ani referenční protokoly.

Třívrstvá architektura modulů je navržena tak, aby agent načítal pouze ty informace, které jsou pro jeho úlohu skutečně potřeba. **Tier 1 (core)** se načítá vždy a obsahuje invariantní fakta o platformě — počet aplikací, agentů, příkazů, aktuální verzi a doctrínu. **Tier 2 (domains)** se načítá podle typu úlohy: vývojářské úlohy načítají development modul, bezpečnostní úlohy načítají security modul, a tak dále. **Tier 3 (reference)** funguje jako lookup tabulka pro detailní protokoly, příkazy a typografické konvence.

Typické scénáře použití tohoto modulu zahrnují onboarding nové relace (agent načte core-platform.md jako první krok), validaci platformových tvrzení proti živým metrikám (NCLB doctrína), audit konzistence napříč dokumentací a synchronizaci verzí mezi CLAUDE.md, AGENTS.md a registrovanými agenty. Modul také slouží jako kanonický zdroj pravdy pro statistiky, které se generují dynamicky pomocí příkazu `mix prismatic.stats.validate`.

Vazba na další moduly je obousměrná: core platform definuje rámec, kterému musí všechny domény odpovídat, a zároveň agreguje výsledky z jednotlivých domén (quality score, doctrine compliance, agent counts). Při aktualizaci tohoto modulu je nutné dodržet doctrínu NWB (No Way Back) — žádné dočasné hacky, jen permanentní řešení s plnou regresí.

## Original English content

# Core Platform Module

[Parent](../README.md)

Core platform documentation and configuration files for the Prismatic Platform.

## Purpose
Central repository for platform-wide documentation, statistics, and configuration management.

## Contents
- **core-platform.md** - Platform statistics and key performance indicators
- Configuration files for the core platform infrastructure
- Platform-wide documentation standards and templates
