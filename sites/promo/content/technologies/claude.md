+++
title = "Claude (Anthropic)"
weight = 41
[extra]
category = "ai-ml"
description = "Advanced AI assistant from Anthropic for code generation, analysis, reasoning, and autonomous agent operations"
url = "https://www.anthropic.com"
version = "Opus 4.5"
icon = "claude"
color = "orange"
+++

## Overview

Claude is the primary frontier AI model powering the Prismatic Platform's most sophisticated operations. Developed by Anthropic, Claude Opus 4.5 provides the reasoning, code generation, and analysis capabilities that drive the platform's autonomous agent system, quality enforcement, and self-evolution mechanisms.

The Prismatic Platform integrates Claude through its Agent SDK for interactive development sessions, code review and generation, architecture analysis, and complex problem-solving. Claude serves as the "brain" behind the platform's most advanced operations -- from the [ARCHER SUPREME](@/glossary/archer-supreme.md) tactical commander to the [quality DNA](@/glossary/quality-dna.md) evolution system.

Claude's integration extends beyond simple API calls -- the platform maintains sophisticated session context management, stack-based conversation tracking, and quality-aware prompting that ensures every Claude interaction adheres to the [NO MERCY](@/capabilities/no-mercy.md), [NO DOUBTS](@/capabilities/no-doubts.md) doctrine.

## Key Features

- **Advanced Reasoning**: Multi-step logical reasoning and analysis
- **Code Generation**: Production-quality [Elixir](@/glossary/elixir.md), TypeScript, SQL, and more
- **Long Context**: 200K+ token context window for large codebases
- **Tool Use**: Function calling for structured agent interactions
- **Vision**: Image and document analysis capabilities
- **Safety**: Constitutional AI alignment for reliable outputs

## Platform Integration

Claude powers the platform's AI-driven development and analysis workflows.

```elixir
defmodule PrismaticClaude.SessionLifecycle do
  use GenServer

  @impl true
  def init(state) do
    hooks = PrismaticClaude.SessionHooks.default_hooks()
    {:ok, Map.put(state, :hooks, hooks)}
  end

  def trigger(phase) when phase in [:session_start, :pre_command, :post_command, :session_end] do
    GenServer.call(__MODULE__, {:trigger, phase})
  end

  @impl true
  def handle_call({:trigger, phase}, _from, state) do
    results = execute_hooks(state.hooks, phase)
    {:reply, {:ok, results}, state}
  end
end
```

## Configuration

```elixir
config :prismatic_claude,
  model: "claude-opus-4-5-20251101",
  max_tokens: 8192,
  session_context_path: ".claude/session-context/",
  stack_conversation_enabled: true,
  quality_dna_path: ".claude/quality-dna/current-state.json"
```

## Related Technologies

- [Ollama](@/technologies/ollama.md) - Local AI alternative
- [OpenAI](@/technologies/openai.md) - Alternative cloud AI provider
- [Lean 4](@/technologies/lean4.md) - [Formal verification](@/glossary/formal-verification.md) companion

## Related Apps

- [prismatic_claude](@/apps/prismatic-claude.md) - Claude integration layer
- [prismatic_agents](@/apps/prismatic-agents.md) - Claude-powered agents
