# Prompt history

Prompt history is append-only, local, and ignored by Git because raw prompts can
contain private data — credentials, client names, unreleased plans. There is no
redaction: the logger deliberately does not attempt unreliable secret scrubbing,
so review a record before copying or sharing it anywhere.

This directory belongs to the `.ai/` session-continuity and prompt-provenance
protocol (vendor-neutral, pure git+filesystem). It is unrelated to `.aiad/`,
the repository's AI-Assisted Development runtime standard, and it complements —
does not replace — the Claude-native notes in `.claude/session-context/`.

Store one prompt manually with:

```sh
printf '%s' "$prompt" | ./scripts/prompt-log --client manual
```

The command accepts optional `--client`, `--session-id`, and `--repository`
metadata. It rejects empty input and never edits an existing entry; records are
published atomically via hard link, so a filename is never overwritten. Claude
Code sessions log automatically through the `UserPromptSubmit` hook wired in
`.claude/settings.json` (`scripts/hooks/log-user-prompt.sh`).

Each Markdown file has a small machine-readable front matter header (one
`key: <JSON value>` line per field) followed immediately by the exact prompt
bytes. Filenames use a sortable UTC timestamp plus a collision-safe random
suffix. `schema_version: 1` identifies the current record format.

Authority note: prompt history is the lowest evidence tier. Repository and Git
state, current session context, and relevant handovers all outrank it — a raw
prompt records what was asked, not what is true or what was done.
