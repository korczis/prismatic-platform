[38;2;248;248;242m# PrismaticOverride - Moral Disengagement Detection Layer[0m

[38;2;248;248;242m[![Elixir](https://img.shields.io/badge/Elixir-1.17+-purple.svg)](https://elixir-lang.org/)[0m
[38;2;248;248;242m[![OTP](https://img.shields.io/badge/OTP-27+-blue.svg)](https://www.erlang.org/)[0m
[38;2;248;248;242m[![Version](https://img.shields.io/badge/version-0.1.0-blue.svg)]()[0m
[38;2;248;248;242m[![Mode](https://img.shields.io/badge/mode-research--only-orange.svg)]()[0m

[38;2;248;248;242mDetection and analysis framework for moral disengagement patterns, rationalization mechanisms, and guilt displacement strategies. Based on Albert Bandura's theory of moral disengagement.[0m

[38;2;248;248;242m**CRITICAL ETHICAL STANCE**: This module exists to **DETECT** and **EXPOSE** moral disengagement patterns. It does NOT generate rationalizations, provide psychological comfort, offer justifications, or create excuses.[0m

[38;2;248;248;242m## Navigation[0m

[38;2;248;248;242m- **[<- Apps Overview](../README.md)** - All applications[0m
[38;2;248;248;242m- **[<- Platform Root](../../README.md)** - Main documentation[0m
[38;2;248;248;242m- **[CLAUDE.md](./CLAUDE.md)** - Architecture & development guide[0m
[38;2;248;248;242m- **[AIAD Standard](../../.aiad/README.md)** - AI-Assisted Development[0m

[38;2;248;248;242m---[0m

[38;2;248;248;242m## Overview[0m

[38;2;248;248;242m`prismatic_override` identifies the eight mechanisms through which people deactivate moral self-regulation (Bandura's framework): moral justification, euphemistic labeling, advantageous comparison, displacement of responsibility, diffusion of responsibility, disregard/distortion of consequences, dehumanization, and attribution of blame.[0m

[38;2;248;248;242mThe module provides pattern detection, drift monitoring, and historical analysis with an ETS-backed pattern cache and continuous ethics validation.[0m

[38;2;248;248;242m## Key Features[0m

[38;2;248;248;242m- **8 Disengagement Mechanism Detectors** - Full coverage of Bandura's moral disengagement taxonomy[0m
[38;2;248;248;242m- **Pattern Cache** - ETS-backed LRU cache (5,000 entries, 30min TTL) for high-performance pattern reuse[0m
[38;2;248;248;242m- **Drift Monitor** - Tracks shifts in moral disengagement patterns over time[0m
[38;2;248;248;242m- **Ethics Enforcement** - Research-only validation layer ensuring detection-only usage[0m
[38;2;248;248;242m- **Audit Trail** - Complete operation logging for accountability[0m
[38;2;248;248;242m- **Severity Classification** - Pattern severity scoring (none/low/medium/high/critical)[0m

[38;2;248;248;242m## Architecture[0m

[38;2;248;248;242m### Supervision Tree[0m

[38;2;248;248;242m```[0m
[38;2;248;248;242mPrismaticOverride.Supervisor (one_for_one)[0m
[38;2;248;248;242m+-- Registry (PrismaticOverride.DetectionRegistry, :unique keys)[0m
[38;2;248;248;242m+-- Task.Supervisor (PrismaticOverride.AnalysisSupervisor)[0m
[38;2;248;248;242m+-- PrismaticOverride.PatternCache (GenServer, ETS-backed LRU)[0m
[38;2;248;248;242m+-- PrismaticOverride.DriftMonitor (GenServer)[0m
[38;2;248;248;242m+-- PrismaticOverride.EthicsValidator (GenServer)[0m
[38;2;248;248;242m```[0m

[38;2;248;248;242m### Module Map[0m

[38;2;248;248;242m| Module | Purpose |[0m
[38;2;248;248;242m|--------|---------|[0m
[38;2;248;248;242m| `PrismaticOverride` | Public facade - detect, analyze, audit operations |[0m
[38;2;248;248;242m| `PrismaticOverride.Detector` | Core pattern detection engine with 8 mechanism types |[0m
[38;2;248;248;242m| `PrismaticOverride.PatternCache` | GenServer: ETS-backed LRU cache |[0m
[38;2;248;248;242m| `PrismaticOverride.DriftMonitor` | GenServer: temporal pattern drift tracking |[0m
[38;2;248;248;242m| `PrismaticOverride.EthicsValidator` | GenServer: research-only constraint enforcement |[0m
[38;2;248;248;242m| `PrismaticOverride.Application` | OTP Application with supervision tree |[0m

[38;2;248;248;242m## Quick Start[0m

[38;2;248;248;242m```bash[0m
[38;2;248;248;242mmix deps.get && mix compile[0m
[38;2;248;248;242mmix test apps/prismatic_override/test[0m
[38;2;248;248;242mmix compile --warnings-as-errors --force[0m
[38;2;248;248;242m```[0m

[38;2;248;248;242m```elixir[0m
[38;2;248;248;242m# Detect moral disengagement patterns[0m
[38;2;248;248;242m{:ok, result} = PrismaticOverride.detect(text, depth: :deep)[0m
[38;2;248;248;242m# => %{patterns: [...], severity: :medium, mechanisms: [:euphemistic_labeling]}[0m

[38;2;248;248;242m# Analyze historical trends[0m
[38;2;248;248;242m{:ok, trends} = PrismaticOverride.analyze_trends(corpus, timeframe: :last_30_days)[0m

[38;2;248;248;242m# Get drift report[0m
[38;2;248;248;242m{:ok, drift} = PrismaticOverride.drift_report()[0m
[38;2;248;248;242m```[0m

[38;2;248;248;242m## Cross-References[0m

[38;2;248;248;242m### Related Apps[0m

[38;2;248;248;242m| App | Relationship |[0m
[38;2;248;248;242m|-----|-------------|[0m
[38;2;248;248;242m| [prismatic_suppression](../prismatic_suppression/README.md) | Epistemic suppression detection (sibling research module) |[0m
[38;2;248;248;242m| [prismatic_influence](../prismatic_influence/README.md) | Influence measurement with ethics enforcement |[0m
[38;2;248;248;242m| [prismatic_narrative](../prismatic_narrative/README.md) | Narrative analysis for disengagement context |[0m
[38;2;248;248;242m| [prismatic_dark](../prismatic_dark/README.md) | Dark pattern analysis |[0m
[38;2;248;248;242m| [prismatic_blackboard](../prismatic_blackboard/README.md) | Shared epistemic state |[0m

[38;2;248;248;242m### Glossary[0m

[38;2;248;248;242m| Term | Definition |[0m
[38;2;248;248;242m|------|-----------|[0m
[38;2;248;248;242m| [Epistemic Pipeline](../../sites/promo/content/glossary/epistemic-pipeline.md) | 16-level knowledge processing pipeline |[0m
[38;2;248;248;242m| [Belief Graph](../../sites/promo/content/glossary/belief-graph.md) | Directed acyclic graph of belief structures |[0m
[38;2;248;248;242m| [NABLA Infinity](../../sites/promo/content/glossary/nabla-infinity.md) | Epistemic framework with 7 axioms |[0m
[38;2;248;248;242m| [ETS](../../sites/promo/content/glossary/ets.md) | Erlang Term Storage backing the pattern cache |[0m
[38;2;248;248;242m| [GenServer](../../sites/promo/content/glossary/genserver.md) | OTP server abstraction |[0m
[38;2;248;248;242m| [Audit Trail](../../sites/promo/content/glossary/audit-trail.md) | Immutable operation logging |[0m

[38;2;248;248;242m### Academy Courses[0m

[38;2;248;248;242m| Course | Relevance |[0m
[38;2;248;248;242m|--------|----------|[0m
[38;2;248;248;242m| [NABLA Infinity Guide](../../sites/promo/content/academy/nabla-infinity-guide.md) | Epistemic framework underpinning detection |[0m
[38;2;248;248;242m| [OTP Fundamentals](../../sites/promo/content/academy/otp-fundamentals.md) | GenServer and supervision patterns |[0m
[38;2;248;248;242m| [Quality Standards](../../sites/promo/content/academy/quality-standards.md) | Quality enforcement for detection accuracy |[0m

[38;2;248;248;242m### Lab Experiments[0m

[38;2;248;248;242m| Lab | Description |[0m
[38;2;248;248;242m|-----|-------------|[0m
[38;2;248;248;242m| [Epistemic Framework](../../sites/promo/content/lab/epistemic-framework.md) | Epistemic detection and validation experiments |[0m
[38;2;248;248;242m| [Drift Detection](../../sites/promo/content/lab/drift-detection.md) | Pattern drift measurement experiments |[0m
[38;2;248;248;242m| [Agent Prototyping](../../sites/promo/content/lab/agent-prototyping.md) | Detection agent design |[0m

[38;2;248;248;242m### AIAD Resources[0m

[38;2;248;248;242m| Resource | Type | Description |[0m
[38;2;248;248;242m|----------|------|-------------|[0m
[38;2;248;248;242m| [NABLA Doctrine](../../.aiad/doctrine/nabla-infinity.doctrine.md) | Doctrine | Epistemic axioms governing detection |[0m
[38;2;248;248;242m| [Addiction Preservation](../../.aiad/doctrine/addiction-preservation.doctrine.md) | Doctrine | Contradiction preservation principles |[0m
[38;2;248;248;242m| [NM/ND Doctrine](../../.aiad/doctrine/no-mercy-no-doubts.doctrine.md) | Doctrine | Quality enforcement |[0m

[38;2;248;248;242m---[0m

[38;2;248;248;242m**CONFIDENTIAL AND PROPRIETARY**[0m
[38;2;248;248;242m*Property of Prismatic Platform. Unauthorized distribution prohibited.*[0m

[38;2;248;248;242m[GHL License](../../docs/ghl/README.md)[0m
