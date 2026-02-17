# 📙 Prismatic Developer Guide

## 🔧 What is Prismatic?

A modular, agent-based, cognitive and formal reasoning system built in Elixir, integrating:
- LLMs (OpenAI, Claude, LM Studio)
- Blackboard memory (Mnesia)
- Trait scoring, personas
- Tactics, simulations, formal logic (Lean 4)

---

## 🧗 Climbing Philosophy

- Small, safe, reversible steps
- Everything is tracked
- No premature abstraction
- Perfection = removal of waste

---

## 📟 System Commands

### Overview
- `!status` – System summary
- `!metrics` – Time/LOC/coverage
- `!timeline` – Development log

### Structure
- `!modules`, `!module Reasoning`, `!missing`
- `!agents`, `!agent ReplayAgent`
- `!ui`, `!ui incomplete`

### QA
- `!tests`, `!doctests`
- `!deps`, `!blocked`

---

## 🧪 Testing & CI

Use `just test` or `mix test`.  
CI validates:
- Elixir + NIFs
- Lean integration
- Module-level quality

---

## ✨ Contribution Workflow

1. Describe the goal
2. Get architecture summary
3. Approve the alignment
4. Wait for implementation
5. Use `!status`, `!timeline` to monitor

Keep the system lean, clear, and introspectable.

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](ghl/README.md)
