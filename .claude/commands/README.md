# `.claude/commands/`

Claude Code načítá vlastní příkazy jen jako `.md` soubory s YAML frontmatterem. JSON definice se
neparsují a nikdy se nenačetly — sedm takových souborů bylo v srpnu 2026 přesunuto do
`.claude/archives/2026-08-15-tooling-migration/commands/`.

Hlavním povrchem pro příkazy jsou dnes **skills** v `.claude/skills/`. Skill je zároveň postup, který
si model vybere sám, i slash příkaz `/jméno`. Nový příkaz zakládej jako skill, ne sem.

Podrobnosti: [`docs/development/claude-code-tooling.md`](../../docs/development/claude-code-tooling.md).
