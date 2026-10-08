# Handovers archive

Continuation records written by the retired ADR-0113 shell protocol, kept byte for byte.

Under that protocol a handover was committed to `.ai/handovers/` on purpose, so that it
survived worktree removal. ADR-0114 replaced the protocol with Majordomus, whose handovers live
in the checkout-local `.ai/local/state/handovers/` and never travel through git. A committed
record deleted with the old tree would have been recoverable only from history, so it is moved
here instead.

| Record | Written | Task |
|---|---|---|
| [`20260901T201905808Z--main--c6ee468--ae854a256588b592.md`](20260901T201905808Z--main--c6ee468--ae854a256588b592.md) | 2026-09-01, `main` at `c6ee4682eb` | hzs_radar protocol transfer (ADR-0113) |

These are history, not current state. A record states what was true at its head; validate
anything in it against git before acting on it. New handovers are written with
`majordomus handover` (see the `/handover` skill).
