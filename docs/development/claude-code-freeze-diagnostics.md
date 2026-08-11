# Claude Code Freeze Diagnostics (macOS / iTerm2 / zsh)

**Verze / Version**: 1.0
**Poslední aktualizace / Last updated**: 2026-06-02
**Stav / Status**: First public revision. Several findings are marked *to be confirmed by reproduction test* — they are hypotheses derived from baseline evidence, not yet validated against a live freeze.
**Doctrine note**: This is a `docs/development/` file — CZE pillar applies in advisory mode. Section headlines and rationale are bilingual (CZ + EN); all commands, identifiers, and technical bodies are English per the machine-language invariant.

---

## 1. Účel / Purpose

Tento průvodce je pro **operátory, kteří provozují více paralelních autonomních Claude Code sessions na macOS** (iTerm2 + zsh), typicky napříč několika `git worktree` strommi. Cílem je dát vám **opakovatelný, evidence-based postup**, jak diagnostikovat zamrznutí (freeze) jedné session, aniž byste ztratili rozdělanou práci nebo poškodili ostatní běžící sessions.

This guide is for **operators running several parallel autonomous Claude Code sessions on macOS** (iTerm2 + zsh), typically across multiple `git worktree` checkouts. It gives you a **repeatable, evidence-first procedure** to diagnose a freeze in one session without losing in-flight work and without disturbing the other running sessions.

What this guide deliberately is **not**:

- It is **not** a "just restart it" cheat sheet. Restarting discards the in-flight turn and destroys the evidence you need to find the actual cause.
- It does **not** claim a single confirmed root cause. The prior design phase (`.claude/runtime/claude-freeze-diagnostics/`) established a system baseline and ruled the shell *out* as the primary cause, but did not reproduce the freeze under instrumentation. Causes below are ranked hypotheses.

Scope of the toolkit this guide documents:

| Script (designed interface) | Role |
|---|---|
| `scripts/dev/claude_session_probe.sh <pid>` | Fast, read-only verdict: is the process running, sleeping, or waiting on I/O? Suggests a freeze class. |
| `scripts/dev/claude_freeze_doctor.sh <pid>` | Full read-only snapshot of one process (state, threads, open files, sockets, environment-safe metadata) into a redacted directory. |
| `scripts/dev/claude_tmux_guardian.sh` | Optional watchdog for sessions running under tmux; observes liveness and records transitions. |

> The three scripts are being implemented in `scripts/dev/` in parallel with this guide. Where this document describes flags or output, it describes the **designed** interface; confirm against `--help` once the scripts land.

---

## 2. Symptomy / Symptoms

Pozorované chování / Observed behavior:

- An autonomous session **stalls mid-turn**. Output stops; the cursor sits idle. The model does not appear to be "thinking" (no spinner progress), but the process is not dead.
- The session frequently **resumes the moment the terminal window/tab regains focus**, or when the operator presses **Ctrl+O** (the non-submitting "safe poke" newline-in-buffer key). This strongly implicates the **terminal/PTY input or wake path**, not the model compute path.
- Several months ago, sending **`SIGUSR1`** to the process reportedly helped nudge a stalled session. As of this investigation that behavior is **unreliable** — it sometimes does nothing. Treat `SIGUSR1` as an undocumented, version-dependent side effect, **not** a supported recovery mechanism.

These symptoms point away from "the machine is overloaded and slow" and toward "the session is blocked waiting for an event that only arrives on focus/keystroke." That is the working hypothesis the collection procedure is designed to confirm or refute.

> **Evidence note**: The system baseline (`PHASE-0-1-SUMMARY.md`) recorded a high load average (1-min ≈ 12 on a 12-core M4 Pro) at capture time. High load can *amplify* a focus/wake stall but does not by itself explain why a keystroke resumes the session. Both factors are tracked separately below.

---

## 3. Root-cause taxonomy (A–E)

The prior design phase produced a freeze classification model with **five categories (A–E), 25 leaf types**. The full model — including the per-type evidence routing matrix and the incident-characterization template — lives in:

> [`.claude/runtime/claude-freeze-diagnostics/freeze-classification-model.md`](../../.claude/runtime/claude-freeze-diagnostics/freeze-classification-model.md)

Condensed table with the one-line **discriminating signal** for each category:

| Class | Name | Discriminating signal (how you tell it apart) |
|---|---|---|
| **A** | User-interface / terminal-input freeze | UI/terminal does not echo input, **but a keystroke or focus change wakes it**; the process underneath is alive and mostly idle. |
| **B** | Process / thread freeze | The process itself is stuck: pinned at high CPU (busy loop) **or** stuck at ~0% CPU blocked on a single operation; focus changes do **not** help. |
| **C** | System / OS freeze | The **whole machine** is affected — every app is slow, swap thrashing, thermal throttle, or disk full. Not specific to one session. |
| **D** | Application-specific hang | A dependent service stalls (external API call, DB query, file-system mount). The process is alive and waiting on a named downstream. |
| **E** | Timing / synchronization freeze | Intermittent, hard to reproduce; appears/clears seemingly at random; classic deadlock/race/lost-wakeup signature. |

For this toolkit's primary symptom (resumes on focus / Ctrl+O), the leading hypotheses are **A1 (input hang)** and **E4 (lost wakeup)** — a wake event the session is waiting for that only fires on PTY activity. **To be confirmed by reproduction test.**

---

## 4. Quick triage flowchart

Use this the moment a session stalls. It narrows to a class in under a minute and tells you which collection step matters most.

```
Session stalled.
│
├─ Is the WHOLE machine slow (other apps, Finder, other terminals lag)?
│     YES → Class C (System/OS). Check load, memory pressure, disk, thermal.
│           Run claude_freeze_doctor on the host, not just the PID.
│     NO  ↓
│
├─ Does Ctrl+C (in that session) get acknowledged / interrupt the turn?
│     YES → Process is reading input and responsive at the TTY layer.
│           Likely Class A (input/echo) — keep going.
│     NO  ↓
│
├─ Does the process have a busy CHILD (high-CPU node/ripgrep/git/test runner)?
│     (find via claude_session_probe / pgrep -P <pid>)
│     YES → Class B or D. The parent is waiting on the child. Snapshot the child too.
│     NO  ↓
│
├─ Does a KEYSTROKE or FOCUS change wake it (Ctrl+O safe-poke, or click the tab)?
│     YES → Class A (input hang) or E4 (lost wakeup). PTY/wake path. HIGH-VALUE finding.
│     NO  ↓
│
├─ Is system load average very high (> ~1.5 × core count)?
│     YES → Class C contributing / B starvation. Reduce parallel sessions, re-test.
│     NO  → Class E (timing/deadlock) candidate. Capture, then attempt reproduction.
```

This is an adaptation of the decision logic in the classification model; treat the leaf assignment as a **best guess** to be confirmed by the collection snapshot.

---

## 5. Collection procedure

**Principle: capture before you touch.** A freeze is volatile evidence. The instant you kill or restart, the class is lost forever.

When a session freezes, **do not act in the frozen terminal**. Open a **second** terminal tab/window and work from there.

### 5.1 Find the PID

```bash
# List every claude process with its full command (helps pick the right worktree)
pgrep -fl claude
```

If you run many sessions, disambiguate by working directory. Each autonomous session typically runs inside its own worktree, so match on the path:

```bash
# Show PID + working directory for each claude process (read-only)
for pid in $(pgrep -f claude); do
  printf '%s\t' "$pid"
  lsof -a -p "$pid" -d cwd -Fn 2>/dev/null | sed -n 's/^n//p'
done
```

Pick the PID whose `cwd` matches the worktree of the frozen session.

### 5.2 Fast verdict (probe)

```bash
scripts/dev/claude_session_probe.sh <pid>
```

Designed output: a one-line verdict plus a few supporting lines — process state (`R`/`S`/`D`/`T`), CPU%, whether it has live children, and a **suggested class**. Use this to decide whether you even need the full snapshot.

### 5.3 Full snapshot (doctor)

```bash
scripts/dev/claude_freeze_doctor.sh <pid>
```

Designed behavior: writes a **redacted** evidence directory (process state, thread summary, open files, sockets, safe environment metadata, load/memory/thermal at capture time) under the diagnostics workspace, e.g.:

```
.claude/runtime/claude-freeze-diagnostics/snapshots/<ISO-8601-timestamp>-<pid>/
```

The snapshot directory is what you attach to an escalation (see §9). It is redacted by the script per the workspace redaction policy ([`redaction-policy.md`](../../.claude/runtime/claude-freeze-diagnostics/redaction-policy.md)): `$HOME` paths, usernames, hostnames, tokens, and private IPs are stripped.

> Run the **probe first** (cheap), then the **doctor** only if you intend to keep the evidence or escalate. Both are read-only and safe to run against a live, non-frozen session too.

---

## 6. Reproduction matrix

The reproduction methodology and the results table you fill in live in:

> [`.claude/runtime/claude-freeze-diagnostics/reproduction-matrix.md`](../../.claude/runtime/claude-freeze-diagnostics/reproduction-matrix.md)

That file is currently a **methodology template** (pre/during/post capture framework) — the actual reproduction results have not yet been recorded. The hands-on, step-by-step version you can run right now is the **actionable playbook**:

> [`.claude/runtime/claude-freeze-diagnostics/ACTIONABLE-PLAYBOOK.md`](../../.claude/runtime/claude-freeze-diagnostics/ACTIONABLE-PLAYBOOK.md)

Highest-value tests (the ones most likely to isolate the cause quickly), in rough priority order:

| Test | Why it is high-value |
|---|---|
| **Worktree isolation** | Run one session alone in its own worktree. If the freeze disappears with no concurrent sessions, the cause is contention/scale, not the binary. |
| **`zsh -f` clean shell** | Launch Claude from a shell with **no** rc files (`zsh -f`). The shell baseline already ruled the shell out as *primary* cause; this confirms whether plugins are a *contributing* factor. |
| **Terminal.app vs iTerm2 A/B** | Same session, same task, different terminal emulator. If only iTerm2 freezes, the cause is in the PTY/terminal-integration layer — consistent with the focus/Ctrl+O symptom. |
| **`DISABLE_ALTERNATE_SCREEN`** | Alternate-screen / TUI redraw is a prime suspect for the "wakes on focus" behavior. Toggle and observe. |
| **`claude -p` headless** | Headless/print mode removes the interactive TUI entirely. If freezes vanish, the interactive renderer is implicated. |

Anything you observe here is **to be confirmed** until you have repeated it at least twice with a captured snapshot.

---

## 7. Safe mitigations

Ranked summary. Full catalogue and validation methodology:

> [`.claude/runtime/claude-freeze-diagnostics/recommended-mitigations.md`](../../.claude/runtime/claude-freeze-diagnostics/recommended-mitigations.md)

> **Hard rule — never send Enter to wake a session.** The safe-poke is **Ctrl+O**, which inserts a newline into the *input buffer* without submitting it. Pressing **Enter / Return** submits whatever is in the buffer to the model and can fire an unintended action in an autonomous session. Use focus changes and Ctrl+O only.

| Tier | Mitigation | When | Notes |
|---|---|---|---|
| **P0** | Focus/unfocus the terminal, then **Ctrl+O** | First response to any stall | Non-destructive, non-submitting. Often resumes the session immediately (consistent with the input-hang hypothesis). |
| **P0** | Reduce the number of concurrent sessions | When load average ≫ core count | Addresses the Class-C contribution. The baseline showed sustained high load; fewer parallel sessions lowers it. |
| **P1** | A/B the terminal emulator (Terminal.app vs iTerm2) | If focus/Ctrl+O reliably wakes it | Isolates the PTY/terminal-integration layer. Diagnostic *and* a workaround if one emulator is clean. |
| **P1** | Run with `DISABLE_ALTERNATE_SCREEN` set | Recurring TUI redraw stalls | Changes the rendering path; confirm effect with a repro test. |
| **P2** | Resolve the mixed install (see §10) | Whenever convenient | Removes a confounding variable so future diagnoses are clean. |
| **P2** | Use `claude -p` headless for unattended runs | New unattended/batch work | Sidesteps the interactive renderer entirely. |

What is **not** recommended as a "fix": force-quit/restart as a *first* action (it destroys evidence — see §8), and relying on `SIGUSR1` (unreliable, version-dependent — see §2).

---

## 8. Emergency recovery

Když je session úplně zaseknutá / When a session is fully stuck — proceed **least-destructive first**. The goal is to recover responsiveness while **preserving the in-flight turn and the evidence**.

1. **Focus / unfocus the terminal.** Click into another window, then back. Costs nothing.
2. **Ctrl+O** (safe-poke). Inserts a newline in the buffer without submitting. Often enough on its own. **Never Enter.**
3. **Fast verdict** from a *second* terminal:
   ```bash
   scripts/dev/claude_session_probe.sh <pid>
   ```
   This tells you whether the process is alive and which class it looks like — without touching it.
4. **Preserve evidence — snapshot BEFORE any kill:**
   ```bash
   scripts/dev/claude_freeze_doctor.sh <pid>
   ```
   This is the non-negotiable step. Killing a frozen session **loses the in-flight turn** and destroys the class signal. Capture first, always.
5. **Only then** consider the operator's decision to restart. Restarting is a *last* resort, chosen by a human after the snapshot exists — not an automatic reflex. If you restart, note in the snapshot directory what you did and whether it helped, so the next freeze is easier to classify.

> Killing the process is acceptable when the operator explicitly decides the in-flight turn is not worth recovering — but the snapshot in step 4 must already exist.

---

## 9. Escalation package for Anthropic / GitHub issue

When you file an issue, attach a complete, **already-redacted** evidence bundle so the maintainers can triage without a back-and-forth.

### Co přiložit / What to attach

- **Claude version + install method** — output of `claude --version` and `which claude`, plus how it was installed (native installer vs Homebrew cask — see §10; note any mixed install).
- **macOS version** — `sw_vers`.
- **iTerm2 version** (or the terminal emulator you use) — Settings → About, or the `CFBundleShortVersionString`.
- **The `claude_freeze_doctor` snapshot directory** — already redacted by the script.
- **Reproduction steps** — from your filled-in results table (§6 / playbook), including which tests froze and what woke them.
- **Classification verdict** — the A–E class (and leaf, if known) from the probe + your triage.

### Copy-paste checklist

```text
[ ] claude --version           output captured
[ ] which claude               output captured (path redacted to $HOME)
[ ] install method noted        (native installer / Homebrew cask / mixed)
[ ] sw_vers                     output captured
[ ] iTerm2 (or terminal) version captured
[ ] claude_freeze_doctor snapshot dir attached (redacted)
[ ] reproduction results table  attached (which tests froze / wake method)
[ ] freeze classification verdict stated (A-E + leaf if known)
[ ] confirmed NO secrets / tokens / private IPs / usernames in attachments
```

Safe commands to collect the version/system facts (paths redacted on output):

```bash
claude --version
which claude | sed "s|$HOME|\$HOME|g"
sw_vers
defaults read /Applications/iTerm.app/Contents/Info CFBundleShortVersionString
```

---

## 10. Known environment notes

These are **confirmed** observations from this machine's baseline. They are not the root cause, but they are confounders to remove or account for.

### 10.1 Mixed Claude Code installation (confirmed)

This machine has **two** Claude Code installations:

| Channel | Version | Status |
|---|---|---|
| Native install (active on `PATH`) | **2.1.160** | Active — this is what runs. |
| Homebrew cask `claude-code` | **2.1.118** (installed); cask formula now offers 2.1.150 | **Shadowed and stale** — present but not on the effective `PATH` ahead of the native binary. |

A mixed install is a diagnostic hazard: it is easy to *think* you are testing one version while running another, and an upgrade of one channel does not touch the other.

**Remediation** — if you do not use the Homebrew-managed copy, remove it so only the native install remains:

```bash
brew uninstall --cask claude-code
```

Then re-confirm a single source:

```bash
which -a claude
claude --version
```

> Do this on a quiet machine, not mid-incident. Removing the shadowed copy is cleanup, not an emergency action.

### 10.2 High baseline load average (observed)

The system baseline recorded load averages around **12 / 8 / 8** (1/5/15-min) on a **12-core Apple M4 Pro, 24 GB RAM** — i.e. roughly at or above core count, sustained. Resource limits are permissive (open-files limit ~1M), so file-descriptor exhaustion is unlikely. High load can **amplify** a focus/wake stall (the scheduler is slower to deliver the wake) but does not on its own explain the keystroke-resume behavior. Reducing the number of concurrent sessions is the cheapest way to remove this confounder. See [`system-baseline.md`](../../.claude/runtime/claude-freeze-diagnostics/system-baseline.md).

### 10.3 Shell ruled out as primary cause (confirmed)

Phase 3 examined the zsh environment — oh-my-zsh + ~8 active plugins/frameworks (starship, asdf, fzf, direnv, zsh-autosuggestions, zsh-syntax-highlighting), a ~1,000-line `.zshrc`, and iTerm2 shell integration. Verdict: **the shell is not the primary cause.** No blocking keybindings, no signal traps, no Claude-specific hooks. The plugins can affect *shell responsiveness* but were not implicated in the Claude session freeze. The `zsh -f` reproduction test (§6) exists to confirm they are not even a *contributing* factor. See [`shell-iterm-baseline.md`](../../.claude/runtime/claude-freeze-diagnostics/shell-iterm-baseline.md) and [`PHASE-3-SUMMARY.md`](../../.claude/runtime/claude-freeze-diagnostics/PHASE-3-SUMMARY.md).

---

## 11. FAQ

**Můžu zachránit rozdělanou práci? / Can I recover my work?**
Usually yes, *if you do not kill the process first*. The in-flight turn lives in the running session. Try focus/unfocus and Ctrl+O (§8) — these are non-destructive and often resume the turn. If you force-quit, the in-flight turn is lost; any files already written to disk remain, but the model's pending action does not. Capture a snapshot before any kill so the turn's context is at least documented.

**Proč ho Ctrl+O probudí? / Why does Ctrl+O wake it?**
Ctrl+O inserts a newline into the input buffer **without submitting**. The fact that it (and a focus change) reliably resumes a stalled session is the strongest signal we have that the freeze is in the **terminal input / PTY wake path** — the session is blocked waiting for an input/focus event that the keystroke supplies. This is the Class A / E4 hypothesis (§3). It is **to be confirmed by reproduction test**, but it is why we treat the PTY layer as the prime suspect and the terminal A/B test as high-value.

**Je bezpečné spustit guardian na živé session? / Is it safe to run the guardian on a live session?**
The probe and doctor are **read-only** and safe to run against a live session at any time — they observe, they do not signal or write to the session. `claude_tmux_guardian.sh` is an **observer** for tmux-hosted sessions; as designed it watches liveness and records transitions. It should not send input or signals to a healthy session. Until the script lands, confirm its behavior with `--help` and run it against a throwaway session first. Do **not** wire any watchdog to auto-restart or auto-kill — that violates the capture-before-touch principle.

**Mám pro neobsluhovanou práci používat `claude -p`? / Should I use `claude -p` for unattended work?**
For genuinely unattended batch work, **yes — prefer `claude -p` (headless/print mode).** It removes the interactive TUI, which is the layer the focus/Ctrl+O symptom implicates, so it sidesteps the most likely freeze path entirely. It also produces cleaner, more reproducible logs. Keep the interactive TUI for work you are actively supervising.

---

## just recipes (proposal)

> **PROPOSAL ONLY — not yet wired into the justfile.** These recipes would wrap the `scripts/dev/` tools for ergonomics. Do not add them until the scripts have landed and their flags are confirmed. Shown here so the interface can be reviewed alongside the docs.

```just
# Fast read-only verdict + full snapshot for one claude PID
claude-doctor pid:
    scripts/dev/claude_session_probe.sh {{pid}}
    scripts/dev/claude_freeze_doctor.sh {{pid}}

# Snapshot only (preserve evidence before any kill)
claude-freeze-snapshot pid:
    scripts/dev/claude_freeze_doctor.sh {{pid}}

# Start the tmux liveness guardian (observer; never auto-kills)
claude-guardian:
    scripts/dev/claude_tmux_guardian.sh

# Print the most recent snapshot directory for escalation attachment
claude-freeze-report:
    ls -dt .claude/runtime/claude-freeze-diagnostics/snapshots/*/ 2>/dev/null | head -1
```

---

## Related documents

- [`ACTIONABLE-PLAYBOOK.md`](../../.claude/runtime/claude-freeze-diagnostics/ACTIONABLE-PLAYBOOK.md) — step-by-step diagnosis you can run right now
- [`freeze-classification-model.md`](../../.claude/runtime/claude-freeze-diagnostics/freeze-classification-model.md) — full A–E taxonomy (25 types)
- [`reproduction-matrix.md`](../../.claude/runtime/claude-freeze-diagnostics/reproduction-matrix.md) — reproduction methodology + results table
- [`recommended-mitigations.md`](../../.claude/runtime/claude-freeze-diagnostics/recommended-mitigations.md) — mitigation catalogue
- [`redaction-policy.md`](../../.claude/runtime/claude-freeze-diagnostics/redaction-policy.md) — what the scripts redact and why
- [`system-baseline.md`](../../.claude/runtime/claude-freeze-diagnostics/system-baseline.md) / [`PHASE-0-1-SUMMARY.md`](../../.claude/runtime/claude-freeze-diagnostics/PHASE-0-1-SUMMARY.md) — system baseline
- [`shell-iterm-baseline.md`](../../.claude/runtime/claude-freeze-diagnostics/shell-iterm-baseline.md) / [`PHASE-3-SUMMARY.md`](../../.claude/runtime/claude-freeze-diagnostics/PHASE-3-SUMMARY.md) — shell baseline (shell ruled out)
