# HYGIENE — Čistota repozitáře (Repository Cleanliness Policy)

**Verze**: 1.1.0 (CZE bilingual upgrade 2026-04-28)
**Autorita**: ARCHER SUPREME (COSMIC CLEARANCE)
**Enforcement**: Pre-commit BLOCKING (Tier 1)
**Pillar**: HYGIENE (18th pillar)

## 🇨🇿 Manažerské shrnutí

Pilíř HYGIENE prosazuje čistotu repozitáře nulovou tolerancí pro OS metadata, build artefakty a dočasné soubory. Tyto soubory nemají v repozitáři co dělat — znečišťují commit historii, způsobují merge konflikty napříč platformami (macOS vs. Windows vs. Linux), prozrazují informace o vývojářově prostředí a zbytečně nafukují clone size. HYGIENE je 18. pilíř doktríny a jeho enforcement běží jako Tier 1 BLOCKING v pre-commit hooku.

**Co je zakázáno commitnout.** Tři kategorie souborů jsou striktně blokované. (1) OS metadata: `.DS_Store` (macOS Finder cache, prozrazuje strukturu adresářů), `Thumbs.db` a `ehthumbs.db` (Windows Explorer thumbnail cache), `Desktop.ini` (Windows folder konfigurace), `__MACOSX/` (metadata z macOS ZIP archivů), `.Spotlight-V100/`, `.Trashes/`, `.fseventsd/` (macOS systémové adresáře). (2) Build artefakty: `*.pyc` a `__pycache__/` (Python bytecode), `*.beam` mimo `_build/` (Erlang compiled moduly), `*.o` a `*.so` (C/C++ object files a shared libraries). (3) Dočasné editor soubory: `*.swp`, `*.swo` (Vim swap), `*~` (backup soubory), `.nfs*` (NFS lock files).

**Proč to platforma vynucuje na úrovni Tier 1.** Build artefakty zaplavují diff šum, který znemožňuje rozumný code review. OS metadata typu `.DS_Store` jsou klasický zdroj merge konfliktů, když na projektu spolupracují vývojáři z macOS a Linuxu. Editor swap soubory mohou obsahovat rozeditovaný kód s tajnými údaji nebo nedokončenými myšlenkami. Žádná z těchto kategorií nemá v Git historii smysl a jejich přítomnost signalizuje neudržovaný workflow.

**Dvouvrstvá obrana.** První linie je `.gitignore`, který by měl obsahovat všechny zakázané vzory — pre-commit hook ale chytá to, co kvůli `git add -f` nebo zapomenutému `.gitignore` propadne. Příkaz `mix check.doctrines --changed --pillar hygiene` skenuje staged soubory a blokuje commit, pokud najde shodu s banned vzory. Pro plný sken celého repozitáře slouží `just validate-hygiene` (užitečné při periodických auditech nebo po importu legacy kódu).

**Praktický dopad.** Pokud commit padne na HYGIENE violation, neobcházej to přidáním `--no-verify` (to je striktně zakázáno). Místo toho odstraň zakázané soubory ze staging area (`git rm --cached <soubor>`), přidej vzor do `.gitignore`, a commit znovu. Pokud potřebuješ commitnout binární artefakt jako legitimní součást releasu (např. ikona, fixture), použij Git LFS nebo umísti soubor mimo zakázané vzory s jasným placement (např. `priv/static/images/`).

## Purpose

Prevent OS metadata files, build artifacts, and temporary files from being committed to the repository. These files pollute the repo, cause merge conflicts, and leak environment information.

## Banned File Patterns

### OS Metadata (BLOCKING)

| Pattern | Source | Risk |
|---------|--------|------|
| `.DS_Store` | macOS Finder | Directory metadata leak |
| `Thumbs.db` | Windows Explorer | Thumbnail cache |
| `Desktop.ini` | Windows Shell | Folder configuration |
| `__MACOSX/` | macOS ZIP archives | Archive metadata |
| `.Spotlight-V100/` | macOS Spotlight | Search index |
| `.Trashes/` | macOS Trash | Deleted file references |
| `.fseventsd/` | macOS FSEvents | File system events |
| `ehthumbs.db` | Windows Explorer | Extended thumbnails |

### Build Artifacts (BLOCKING)

| Pattern | Source | Risk |
|---------|--------|------|
| `*.pyc` | Python bytecode | Compiled artifacts |
| `__pycache__/` | Python cache | Bytecode cache directory |
| `*.beam` (outside `_build/`) | Erlang compiled | Compiled modules |
| `*.o` | C/C++ object files | Compiled objects |
| `*.so` | Shared libraries | Binary artifacts |

### Temporary Files (BLOCKING)

| Pattern | Source | Risk |
|---------|--------|------|
| `*.swp` | Vim swap | Editor state |
| `*.swo` | Vim swap | Editor state |
| `*~` | Backup files | Editor backups |
| `.nfs*` | NFS lock files | Network filesystem |

## Enforcement

The HYGIENE pillar is enforced at two levels:

1. **Pre-commit hook (Tier 1 BLOCKING)**: `mix check.doctrines --changed --pillar hygiene` scans staged files for banned patterns and blocks the commit if any are found.

2. **.gitignore**: The repository `.gitignore` should list all banned patterns as a first line of defense. The pre-commit hook catches anything that slips through.

## Validation

```bash
mix check.doctrines --changed --pillar hygiene   # Check staged files
just validate-hygiene                              # Full repository scan
```

## Rationale

- `.DS_Store` files cause unnecessary merge conflicts and leak directory structure
- `Thumbs.db` files are Windows-specific and irrelevant to the project
- `__MACOSX/` directories leak macOS metadata from ZIP extractions
- Build artifacts belong in `.gitignore`, not in the repository
- Temporary files from editors should never be committed
