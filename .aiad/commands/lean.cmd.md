# /lean

## Description

Executes Lean 4 code or proves a theorem. This command uses the `lean-specialist` agent to generate
and verify Lean 4 code.

## Command Specification

`command-spec yaml id: "lean" name: "/lean" version: "1.0.0" agent: "lean-specialist.v1" parameters: - name: "code" type: "string" required: true description: "The Lean 4 code to execute or the theorem to prove."`

## Usage `/lean "theorem hello_world : 2 + 2 = 4 := rfl"`

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](../../docs/ghl/README.md)
