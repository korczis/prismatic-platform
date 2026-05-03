+++
title = "MCP Service"
weight = 100

[extra]
category = "infrastructure"
description = "Model Context Protocol service enabling AI model integration with external tools and data."
related_terms = ["model-context-protocol", "api-key", "integration", "claude", "llm-integration"]
author = "Tomas Korcak (korczis)"
date_created = "2026-05-03"
date_modified = "2026-05-03"
tags = ["glossary", "infrastructure"]
quality_score = 35
status = "stub"
+++

## Definition

**MCP Service** refers to services exposing the Model Context Protocol (MCP) specification, enabling LLMs and AI assistants to interact with external tools, databases, and systems in a standardized way. MCP services abstract away protocol details and provide a common interface for tool discovery, execution, and result handling.

The Prismatic Platform exposes multiple MCP services to the [Claude](@/glossary/claude.md) integration layer, allowing AI-augmented agents to access glossary, adapter, and intelligence data programmatically. MCP services in Prismatic follow a self-registering pattern where tools declare their inputs, outputs, and authentication requirements at startup.

## See Also

- [Glossary index](@/glossary/_index.md)

---

> **Stub status**: This entry is a structurally complete stub created during
> the 2026-05-03 NLLB content-completion sweep. The definition above is a
> minimum-viable scaffold; full treatment with worked examples, references,
> and cross-domain context is part of the ongoing knowledge-base buildout.
> See `<!-- NLLB:PLANNED_OK -->` doctrine marker.

<!-- NLLB:PLANNED_OK -->
