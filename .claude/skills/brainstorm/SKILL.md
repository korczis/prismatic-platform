---
name: brainstorm
description: Intelligent brainstorming command with codebase-aware context gathering and ranked idea generation
argument-hint: [TOPIC or CHALLENGE]
allowed-tools: Task, Read, Bash, Grep, Glob, Edit
---

# /brainstorm — Intelligent Brainstorming

When the user invokes `/brainstorm $ARGS`, execute this workflow:

## Step 1: CONTEXT — Parse the Topic

- Extract the brainstorming topic from `$ARGS`.
- Classify it: **codebase** (references code, architecture, tests, performance) or **general** (strategy, process, design decisions).
- State the topic back to the user in one sentence to confirm understanding.

## Step 2: EXPLORE — Gather Relevant Context (Codebase Topics Only)

If the topic relates to the codebase:

1. Use `Grep` and `Glob` to find relevant files, modules, patterns, and existing implementations related to the topic.
2. Use `Read` to inspect key files (up to 5) that are most relevant — config files, core modules, test suites, mix.exs, etc.
3. Use `Bash` to run lightweight commands if needed (e.g., `mix test --list` for test counts, `wc -l` for size estimates).
4. Summarize findings in 3-5 bullet points: what exists today, current constraints, known pain points.

If the topic is general, skip exploration and proceed directly to generation.

## Step 3: GENERATE — Produce 5-10 Ranked Ideas

Generate ideas in a markdown table with these columns:

| # | Idea | Description | Effort | Impact | Risk |
|---|------|-------------|--------|--------|------|

Rules for generation:
- Each description is 1-2 sentences, concrete and actionable.
- **Effort**: Low (< 1 day), Medium (1-3 days), High (3+ days).
- **Impact**: Low (minor improvement), Medium (notable improvement), High (transformative).
- **Risk**: Low (safe, reversible), Medium (needs testing), High (breaking changes possible).
- Aim for a mix: at least 2 Low-effort ideas, at least 2 High-impact ideas, at least 1 unconventional/creative idea.

## Step 4: RANK — Sort by Value

After generating, re-sort the table by **Impact/Effort ratio** (highest value first):
- High Impact + Low Effort = top of list
- Low Impact + High Effort = bottom of list
- Use Risk as a tiebreaker (lower risk wins).

Add a **Quick Wins** callout highlighting the top 2-3 ideas that deliver the most value with least effort.

## Step 5: DEEP DIVE — Interactive Follow-Up

End with this prompt to the user:

> **Which ideas would you like to explore further?** Pick one or more numbers and I will:
> - Break it into concrete implementation steps
> - Identify affected files and modules
> - Estimate a more detailed timeline
> - Flag dependencies and prerequisites

If the user picks an idea, produce a detailed action plan with specific file paths, code patterns, and sequenced steps. Keep each step under 5 minutes of work (M5M compliant).

## Output Format

```
## Brainstorm: [Topic]

### Context
[1-sentence topic confirmation]
[3-5 bullet points of codebase findings, if applicable]

### Ideas (Ranked by Value)
[Table from Step 3, sorted per Step 4]

### Quick Wins
[Top 2-3 highest-value ideas highlighted]

### Next Steps
[Deep dive prompt from Step 5]
```
