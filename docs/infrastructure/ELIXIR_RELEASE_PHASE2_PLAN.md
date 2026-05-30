# FÁZE 2 — Realizační plán: Elixir release platformy na jetson-tx2

**Stav dokumentu**: research + plánování (NIC se nestaví)
**Datum**: 2026-05-30
**Cílový stroj**: `jetson-tx2` (Jetson TX2, ARM64/aarch64, Ubuntu 18.04.6 bionic — EOL)
**Cílový projekt**: `/home/korczis/dev/prismatic-platform` (umbrella, release `prismatic`)

---

## 1. Shrnutí pro netrpělivé (TL;DR)

OTP 28.1 **se na tomto stroji reálně postaví — ALE pouze v emulátorovém režimu (`--disable-jit`)**. Důvod: JIT (BeamAsm) používá knihovnu asmjit, jejíž zdroj `asmjit/core/virtmem.cpp` selhává s **internal compiler error (segfault)** už na gcc 8.4 na bionic ([erlang/otp#8668](https://github.com/erlang/otp/issues/8668)). Náš gcc je **starší 7.5.0**, takže pokus o JIT build je předem ztracený. Emulátorová varianta C++17 nevyžaduje a postaví se s gcc 7.5 / OpenSSL 1.1.1 bez problémů.

**Cena za `--disable-jit`**: ztráta JIT akcelerace BEAM (typicky 1.3–2× pomalejší čistě CPU-bound Erlang kód). Pro I/O-bound a DB-bound platformu jako Prismatic je dopad přijatelný; výkonové limity (page load < 250 ms) jsou dány hlavně DB/render, ne raw BEAM throughputem. Toto je **interní dev/staging box na Jetsonu**, ne produkční hot path.

---

## 2. Ověřená fakta o prostředí (změřeno na stroji)

| Položka | Hodnota | Důsledek |
|---------|---------|----------|
| OS | Ubuntu 18.04.6 bionic (EOL) | žádné nové apt balíčky toolchainu |
| Arch | aarch64 (ARM64), Jetson TX2 | JIT na ARM64 existuje od OTP 25, ale viz gcc problém |
| gcc / g++ | 7.5.0 | C++14 default; C++17 jen částečně → JIT build selže |
| glibc | 2.27 | OK pro source build, blokuje precompiled OTP 28 |
| OpenSSL | 1.1.1 (+ `libssl-dev` 1.1.1) | ≥ 0.9.8 minimum splněno; crypto se postaví |
| CMake | 3.25.2 | dostupné (nepovinné pro OTP) |
| RAM | 7,7 GB (~3 GB volných) + 3,8 GB swap | dostatečné pro build (paralelizmus omezit) |
| CPU | 4 jádra | `make -j2` bezpečné (nízká volná RAM) |
| Disk | `/` má **806 GB volných** | žádné omezení |
| Systémový Erlang | OTP 20 (BEAM 9.2), `/usr/bin/erl` | NEPOUŽITELNÉ pro Elixir 1.19 |
| asdf / kerl / mix / node | **CHYBÍ** | nutno doinstalovat |
| Dev deps | `automake`, `autoconf`, `libncurses5-dev`, `libssl-dev`, `libwxgtk*-dev` přítomné | základ pro OTP build hotový |

### Datová vrstva (běží nativně)
- PostgreSQL 16 — port 5432, DB `prismatic_dev`
- Meilisearch — port 7700
- Redis — port 6379

### `.tool-versions` požaduje
```
erlang 28.1
elixir 1.19.0-otp-28
nodejs 24.8.0
```

---

## 3. Feasibility verdikt po jednotlivých otázkách

### 3.1 Postaví se OTP 28.1 na gcc 7.5 / bionic?

**ANO, ale jen s `--disable-jit`.** Důkazy:

- OTP 28 build vyžaduje C++ kompilátor s **C++17 pouze tehdy, je-li zapnut JIT** (BeamAsm/asmjit). Bez JITu se build C++ částí (asmjit) přeskočí a používá se klasický emulátor. ([Building and Installing Erlang/OTP](https://www.erlang.org/doc/system/install.html))
- Konkrétní blocker: `asmjit/core/virtmem.cpp:288` shazuje gcc **8.4.0** internal compiler errorem na Ubuntu 18.04 při buildu OTP 27 JIT ([erlang/otp#8668](https://github.com/erlang/otp/issues/8668)). gcc 7.5 < 8.4 → totéž nebo horší. JIT na bionic s tímto toolchainem je neprůchozí.
- OpenSSL: minimum je 0.9.8; máme 1.1.1 → `crypto` se postaví. OTP 28 navíc nese embedded 3pp alternativy (`--enable-use-embedded-3pp-alternatives`) pro případ problémů.
- Float→string: bez plného C++17 použijeme **built-in ryu** (default, žádný C++17 nepotřebuje). Pozor: NEpoužívat `--disable-builtin-ryu`, ten by C++17 vyžadoval.

**Reálné `KERL_CONFIGURE_OPTIONS` pro tento box**:
```
--disable-jit --without-javac --enable-builtin-ryu
```
Volitelně `--without-wx` pokud nechceme GUI (wx je přítomné, ale pro server release zbytečné a zrychlí build):
```
--disable-jit --without-javac --without-wx --without-debugger --without-observer --without-et
```

### 3.2 Možnosti získání toolchainu (seřazeno dle pracnosti/rizika)

| # | Cesta | Pracnost | Riziko | Verdikt |
|---|-------|----------|--------|---------|
| **a** | **asdf + kerl build OTP 28.1 ze zdroje s `--disable-jit`** | střední (~40–70 min build) | **nízké** | ✅ **DOPORUČENO** |
| b | Postavit gcc 10/11 ze zdroje, pak OTP 28 s JIT | velmi vysoká (gcc build 2–4 h na TX2, riziko OOM) + JIT bonus malý | vysoké | ❌ neúměrné |
| c | Precompiled esl-erlang pro bionic arm64 | — | — | ❌ **NEEXISTUJE** pro OTP 28 (cloudamqp/packagecloud má jen do ~OTP 24.x na bionic arm64) |
| d | Kompromis: nižší OTP/Elixir | nízká | nízká | ⚠️ fallback, ale není nutný — viz níže |

Poznámky:
- **(c)** ověřeno: Erlang Solutions / cloudamqp packagecloud mají pro `ubuntu/bionic` arm64 `esl-erlang` max `24.3.4.2`. Žádný OTP 26/27/28 prebuilt pro bionic-arm64 neexistuje. Precompiled cesta odpadá.
- **(b)** PPA `ubuntu-toolchain-r/test` pro bionic poskytuje gcc-10/11 pro **amd64/i386**, NE pro arm64. gcc 10/11 by se musel stavět ze zdroje — na TX2 hodiny práce a riziko OOM (4 GB efektivní RAM). JIT zisk na I/O-bound platformě to nevyváží.
- **(d)** Kompromis NENÍ potřeba: cílové OTP 28.1 jde postavit (varianta a). `.tool-versions` zůstává beze změny. Pokud by build (a) z jakéhokoli důvodu selhal, fallback je OTP 27.x se stejným `--disable-jit` (a Elixir `1.18.x-otp-27`), což vyžaduje dotčení `.tool-versions` — viz sekce 7.

### 3.3 Elixir 1.19.0-otp-28 — vyžaduje OTP 26+?

**ANO, potvrzeno.** Elixir 1.19 má minimum OTP 26.0; oficiální instalační stránka přímo uvádí dvojici Elixir 1.19.x + OTP 28.1 ([Installing Elixir](https://elixir-lang.org/install.html), [Compatibility and deprecations](https://hexdocs.pm/elixir/compatibility-and-deprecations.html)). Build Elixiru je **rychlý** (precompiled přes asdf nebo `make` během ~1–2 min), protože jen potřebuje funkční OTP. Suffix `-otp-28` znamená, že asdf stáhne Elixir precompiled buildnutý proti OTP 28 — vyžaduje tedy nainstalované OTP 28 jako runtime. To máme z kroku (a).

### 3.4 Časový odhad kroků na Jetson TX2

| Krok | Odhad |
|------|-------|
| Instalace asdf + pluginy | 1–2 min |
| Doinstalace build deps (apt) | 2–5 min |
| Build OTP 28.1 ze zdroje (`--disable-jit`, `-j2`) | **40–70 min** (TX2 je pomalý; bez JIT je build naopak o něco kratší, protože se vynechá asmjit C++) |
| Install Elixir 1.19.0-otp-28 (precompiled) | 1–2 min |
| Install nodejs 24.8.0 (precompiled arm64) | 2–4 min |
| `mix deps.get` (umbrella, ~stovky deps) | 5–15 min (síť) |
| `MIX_ENV=prod mix assets.deploy` | 3–8 min (esbuild/tailwind standalone arm64 binárky) |
| `MIX_ENV=prod mix release` (assemble + tar 92 apps) | 15–40 min (compile celé umbrelly) |
| systemd unit + první start | 5–10 min |
| **Celkem** | **~1,5–2,5 hodiny** (dominantní: OTP build + umbrella compile) |

### 3.5 Po toolchainu: build → runtime.exs → systemd

Viz krok-za-krokem v sekci 5–6.

---

## 4. Doporučená cesta (1 hlavní + fallback)

### HLAVNÍ: asdf + kerl, OTP 28.1 emulátor (`--disable-jit`)
- Zachovává `.tool-versions` beze změny (erlang 28.1, elixir 1.19.0-otp-28, nodejs 24.8.0).
- Žádné modifikace kódu platformy.
- Jediný kompromis: BEAM bez JIT.

### FALLBACK: OTP 27.x + Elixir 1.18.x, rovněž `--disable-jit`
- Aktivuje se jen pokud OTP 28.1 source build selže z nečekaného důvodu (např. nová C++ závislost).
- Vyžaduje úpravu `.tool-versions` (`erlang 27.x`, `elixir 1.18.x-otp-27`) a ověření, že `mix.exs` (`elixir: ">= 1.17.0"`) je stále splněno — JE (1.18 ≥ 1.17).
- Toto je degradace cíle, ne preferovaná varianta.

---

## 5. Krok-za-krokem: toolchain + build

> Všechny příkazy běží jako `korczis` na `jetson-tx2`, v `/home/korczis/dev/prismatic-platform`. Sudo je passwordless.

### 5.1 Doinstalace build závislostí (apt)
```bash
sudo apt-get update
sudo apt-get install -y \
  build-essential autoconf m4 libncurses5-dev \
  libssl-dev libsctp-dev \
  unixodbc-dev \
  git curl
# wx/java NEPOTŘEBUJEME pro server release → konfigurujeme je out přes KERL_CONFIGURE_OPTIONS
```

### 5.2 Instalace asdf (verze CLI, bez závislosti na předřazeném Erlangu)
```bash
git clone https://github.com/asdf-vm/asdf.git ~/.asdf --branch v0.14.1
echo '. "$HOME/.asdf/asdf.sh"' >> ~/.zshrc
. "$HOME/.asdf/asdf.sh"

asdf plugin add erlang  https://github.com/asdf-vm/asdf-erlang.git
asdf plugin add elixir  https://github.com/asdf-vm/asdf-elixir.git
asdf plugin add nodejs  https://github.com/asdf-vm/asdf-nodejs.git
```

### 5.3 KLÍČOVÉ — build OTP 28.1 bez JIT
```bash
# Emulátorový build pro gcc 7.5 / bionic — JIT vypnut, ryu built-in, bez GUI/javac.
export KERL_CONFIGURE_OPTIONS="--disable-jit --enable-builtin-ryu --without-javac --without-wx --without-debugger --without-observer --without-et"
# Omez paralelizmus kvůli RAM (~3 GB volných):
export MAKEFLAGS="-j2"
# Volitelně: build log
export KERL_BUILD_BACKEND=git   # rychlejší fetch (jen tag)

asdf install erlang 28.1        # 40–70 min na TX2
```
**Verifikace** (musí projít BEZ chyby a NESMÍ hlásit JIT):
```bash
asdf local erlang 28.1
erl -noshell -eval 'io:format("~s / jit=~p~n",[erlang:system_info(otp_release), erlang:system_info(emu_flavor)]), halt().'
# Očekávané: "28 / jit=emu"  (emu = emulátor, ne jit)
```
Pokud build přesto spadne na asmjit/C++17: `KERL_CONFIGURE_OPTIONS` musí obsahovat `--disable-jit` — ověř `~/.asdf/plugins/erlang/kerl-home/builds/.../otp_build*` log, hledej řádek `JIT: no`.

### 5.4 Build Elixir + nodejs (rychlé, precompiled)
```bash
asdf install elixir 1.19.0-otp-28   # precompiled, ~1–2 min, vyžaduje OTP 28 runtime
asdf install nodejs 24.8.0          # precompiled arm64, ~2–4 min
asdf local elixir 1.19.0-otp-28
asdf local nodejs 24.8.0

mix local.hex --force
mix local.rebar --force
elixir --version   # ověř: Erlang/OTP 28, Elixir 1.19.0
```

### 5.5 Závislosti + assety + release
```bash
cd /home/korczis/dev/prismatic-platform

# Načti runtime env (DATABASE_URL, MEILISEARCH_*, PORT, PHX_HOST, …)
source .envrc.local

export MIX_ENV=prod
mix deps.get --only prod

# Assety: esbuild/tailwind standalone binárky (arm64) — Node netřeba pro samotný build,
# ale je v .tool-versions kvůli případným JS toolům.
mix assets.setup        # stáhne esbuild + tailwind standalone (linux-arm64)
mix assets.deploy       # tailwind --minify + esbuild --minify + phx.digest

# Sestav release. mix.exs MÁ `def releases` → release :prismatic, steps [:assemble, :tar].
mix release prismatic
# Výstup: _build/prod/rel/prismatic/  +  _build/prod/prismatic-0.6.0.tar.gz
```

**Co je v `mix.exs` ověřeno**:
- `releases: releases()`, release `:prismatic`, `include_executables_for: [:unix]`, `steps: [:assemble, :tar]`, `cookie: "${RELEASE_COOKIE}"`, `strip_beams` v prod.
- Release agreguje jádrové apps (`prismatic`, `prismatic_web`, `prismatic_api`, `prismatic_crawler`, `prismatic_agents`, `prismatic_kernel`, `prismatic_mcp`, `prismatic_presales`, `prismatic_academy`, `prismatic_safety :transient`, `prismatic_transcendence :temporary`, `prismatic_quantum_security`, `prismatic_flatzone`).
- `Config.Reader` runtime config se čte z `releases/0.6.0/runtime.exs` (RELEASE_ROOT).
- `consolidate_protocols: true` v prod — pozor na build čas, ne na funkčnost.

---

## 6. Runtime config + systemd

### 6.1 Jak `config/runtime.exs` čte env (ověřeno)
Runtime config je release-safe (`Config.config_env()` v `try/rescue`, default `:prod`). Klíčové proměnné:

| Proměnná | Default v runtime.exs | Zdroj na tomto stroji |
|----------|----------------------|------------------------|
| `MIX_ENV` | `"prod"` | nastavit `prod` |
| `DATABASE_URL` | (preferováno) jinak `DB_HOST/DB_PORT/DB_USER/DB_PASSWORD/DB_NAME` | `.envrc.local` → PG 16 / `prismatic_dev` :5432 |
| `REDIS_URL` / `REDIS_HOST`+`REDIS_PORT` | `redis://localhost:6379/0` | běžící Redis :6379 (default stačí) |
| `MEILISEARCH_HOST` / `MEILISEARCH_URL` | — | `.envrc.local` → Meili :7700 |
| `MEILISEARCH_API_KEY` / `MEILISEARCH_MASTER_KEY` | — | `.envrc.local` |
| `PORT` | `8080` (pozn.: web fallback `8080`, ne 4000) | `.envrc.local` (`PORT`) |
| `PHX_HOST` | `prismatic-reality.com` | `.envrc.local` (`PHX_HOST`) |
| `PHX_SERVER` | musí být `"true"`/`"1"` | **nastavit `PHX_SERVER=true`** (jinak web neposlouchá) |
| `SECRET_KEY_BASE` | **POVINNÉ v prod, žádný fallback** — runtime.exs `raise`uje | **vygenerovat** (viz níže) |
| `POOL_SIZE` / `DB_POOL_SIZE` | `20` | dle RAM klidně snížit na `10` |

> ⚠️ **Pozor na dvě věci**:
> 1. `SECRET_KEY_BASE` je tvrdě vyžadováno — bez něj release při startu spadne s `raise`.
> 2. Web port: runtime.exs má fallback `PORT=8080`, kdežto systemd unit v repu defaultuje `PHX_PORT=4000`. Sjednotit: použít `PORT` z `.envrc.local` a v env-file pro systemd nastavit stejnou hodnotu.

Vygenerování secretu:
```bash
mix phx.gen.secret    # 64-bytový base64; ulož do /etc/prismatic/prismatic.env jako SECRET_KEY_BASE
```

### 6.2 systemd unit — navázat na `rel/systemd/prismatic.service`
V repu **už existuje** plně okomentovaný `rel/systemd/prismatic.service` (+ `prismatic.env.template`, `prismatic.socket`, `prismatic-health-check.{service,timer}`, `prismatic-start-stop.sh`). Pro tento stroj je potřeba **upravit cesty a hardening**, protože unit počítá s `/opt/prismatic` a dedikovaným uživatelem `prismatic`. Dvě varianty:

**Varianta A (produkčně čistá, doporučená):** rozbalit tar do `/opt/prismatic`, vytvořit uživatele `prismatic`.
```bash
sudo useradd --system --home /var/lib/prismatic --shell /usr/sbin/nologin prismatic
sudo mkdir -p /opt/prismatic /var/lib/prismatic /var/log/prismatic /etc/prismatic /opt/prismatic/state
sudo tar -xzf _build/prod/prismatic-0.6.0.tar.gz -C /opt/prismatic
sudo chown -R prismatic:prismatic /opt/prismatic /var/lib/prismatic /var/log/prismatic /opt/prismatic/state

# env-file z template
sudo cp rel/systemd/prismatic.env.template /etc/prismatic/prismatic.env
sudo chmod 600 /etc/prismatic/prismatic.env
# vyplnit: DATABASE_URL, REDIS_URL, MEILISEARCH_HOST, MEILISEARCH_API_KEY,
#          SECRET_KEY_BASE, RELEASE_COOKIE, PHX_HOST, PHX_PORT/PORT, PHX_SERVER=true

sudo cp rel/systemd/prismatic.service /etc/systemd/system/prismatic.service
sudo systemctl daemon-reload
```

**Úpravy unitu nutné pro jetson-tx2 / Ubuntu 18.04 (systemd 237)**:
- `MemoryLimit=2G` → tegra má jen ~7,7 GB; nech 2G nebo zvedni na `3G` (umbrella + DB connections). `MemoryLimit=` je na systemd 237 OK (novější alias je `MemoryMax`).
- `CPUQuota=200%` (2 ze 4 jader) — vyhovuje TX2.
- `MemoryDenyWriteExecute` je v unitu **zakomentováno** — správně: i bez JITu BEAM loader může mapovat W^X; nechat zakomentované.
- `ExecCondition=` (systemd ≥ 243). **Bionic má systemd 237 → `ExecCondition` NENÍ podporováno** a způsobí chybu jednotky. **Odstranit/zakomentovat** `ExecCondition` řádek, případně přesunout health-gate do `ExecStartPre`.
- `ProtectKernelLogs` (systemd ≥ 244) a `RestrictNamespaces`/`LockPersonality` (≥ 235) — `ProtectKernelLogs` na 237 neexistuje → **zakomentovat**, jinak unit selže. Ostatní (`ProtectSystem=strict`, `NoNewPrivileges`, `PrivateTmp`) na 237 fungují.
- `Requires=postgresql.service redis.service` — služby běží nativně; ověř názvy unitů (`systemctl list-units | grep -E 'postgres|redis|meili'`) a uprav `After=`/`Requires=` na reálné názvy (Meilisearch nemusí mít systemd unit).
- `ExecStartPre=.../bin/prismatic eval "Prismatic.Release.migrate()"` — `Prismatic.Release.migrate/0` v `apps/prismatic/lib/prismatic/release.ex` **existuje** (spouští migrace přes `Application` ecto_repos). Ponechat.

**Varianta B (rychlý dev smoke-test bez /opt, bez systemd):** spustit přímo z `_build`.
```bash
source .envrc.local
export MIX_ENV=prod PHX_SERVER=true SECRET_KEY_BASE=$(mix phx.gen.secret) RELEASE_COOKIE=$(openssl rand -base64 32)
_build/prod/rel/prismatic/bin/prismatic eval "Prismatic.Release.migrate()"
_build/prod/rel/prismatic/bin/prismatic start          # foreground
# nebo: ... daemon  (pozadí),  ... remote  (připojení do běžícího uzlu)
```

### 6.3 Start proti běžící datové vrstvě
1. Ověř, že PG 16 / Meili / Redis poslouchají (`pg_isready -h localhost`, `curl localhost:7700/health`, `redis-cli ping`).
2. Naplň env-file správnými URL (DB `prismatic_dev`, Meili master key z `.envrc.local`).
3. Spusť migrace (`bin/prismatic eval "Prismatic.Release.migrate()"`).
4. `sudo systemctl enable --now prismatic` (varianta A) nebo `bin/prismatic start` (varianta B).
5. Smoke: `curl -sf http://localhost:${PORT:-4000}/health`.

---

## 7. Fallback procedura (jen když OTP 28.1 build selže)

```bash
# 1) Zkus OTP 27.x stejnou cestou (--disable-jit) — stejné riziko, ale starší asmjit
export KERL_CONFIGURE_OPTIONS="--disable-jit --enable-builtin-ryu --without-javac --without-wx"
asdf install erlang 27.3
asdf install elixir 1.18.4-otp-27
# 2) Uprav .tool-versions:
#    erlang 27.3
#    elixir 1.18.4-otp-27
#    nodejs 24.8.0
# 3) Ověř mix.exs `elixir: ">= 1.17.0"` → 1.18 vyhovuje. Žádná změna kódu nutná.
```
Toto je **degradace cíle** — `.tool-versions` se mění, takže se musí zdokumentovat a odsouhlasit (jde proti deklarovanému stavu repa).

---

## 8. Rizika a mitigace

| Riziko | Pravděpodobnost | Dopad | Mitigace |
|--------|-----------------|-------|----------|
| OTP 28 build spadne i bez JIT (nová C++ závislost) | nízká | vysoký | fallback OTP 27 (sekce 7); ověřit `--disable-jit` v build logu |
| OOM během umbrella compile (92 apps, ~3 GB volných) | **střední** | střední | `MAKEFLAGS=-j2`, build compile přes `ERL_FLAGS="+S 2"`, vypnout ostatní procesy, využít 3,8 GB swap |
| `consolidate_protocols: true` v prod prodlouží/zkomplikuje compile | nízká | nízký | je to záměr; jen delší build |
| Bez JITu pomalejší BEAM (1.3–2× CPU-bound) | jistá | nízký–střední | platforma I/O-bound; akceptováno pro dev/staging box |
| systemd 237 nezná `ExecCondition`/`ProtectKernelLogs` | **jistá** | střední (unit nestartuje) | zakomentovat tyto direktivy (sekce 6.2) |
| `SECRET_KEY_BASE` chybí → release `raise` při startu | jistá bez akce | vysoký | `mix phx.gen.secret` do env-file |
| Port mismatch (runtime 8080 vs systemd 4000) | střední | střední | sjednotit `PORT`/`PHX_PORT` v env-file |
| Meilisearch nemá systemd unit → `Requires=` selže | střední | střední | upravit `After=`/`Requires=` na reálné názvy, Meili dát jen do `After=` nebo vynechat |
| esbuild/tailwind standalone arm64 binárka se nestáhne | nízká | střední | ověřit `mix assets.setup`; arm64 buildy esbuildu existují |
| asdf vyžaduje předřazený `erl`? | žádná | — | asdf-erlang staví přes kerl ze zdroje, systémový OTP 20 nepřekáží |

---

## 9. VERDIKT

**OTP 28.1 je na tomto boxu reálné — ale výhradně v emulátorovém režimu `--disable-jit`.** JIT (BeamAsm/asmjit) se s gcc 7.5 na bionic nepostaví; už gcc 8.4 tam selhává internal compiler errorem ([otp#8668](https://github.com/erlang/otp/issues/8668)), náš kompilátor je starší. Emulátorová varianta C++17 nepotřebuje, OpenSSL 1.1.1 a přítomné dev knihovny stačí, a `.tool-versions` (erlang 28.1, elixir 1.19.0-otp-28, nodejs 24.8.0) zůstává **beze změny i bez jediného zásahu do kódu platformy**. Jediná cena je ztráta JIT akcelerace, což je pro I/O- a DB-bound Prismatic na interním Jetson dev/staging stroji přijatelný kompromis. **Doporučuji jít hlavní cestou (asdf + kerl, OTP 28.1 `--disable-jit`); kompromisní nižší verzi (OTP 27 / Elixir 1.18) držet jen jako fallback pro případ neočekávaného selhání buildu.**

---

## Zdroje
- [Building and Installing Erlang/OTP — Erlang System Documentation](https://www.erlang.org/doc/system/install.html)
- [erlang/otp#8668 — asmjit/core/virtmem.cpp internal compiler error (gcc 8.4, Ubuntu 18.04)](https://github.com/erlang/otp/issues/8668)
- [BeamAsm, the Erlang JIT](https://www.erlang.org/doc/apps/erts/beamasm.html)
- [kerl — Easy building and installing of Erlang/OTP](https://github.com/kerl/kerl)
- [Installing Elixir](https://elixir-lang.org/install.html)
- [Elixir — Compatibility and deprecations](https://hexdocs.pm/elixir/compatibility-and-deprecations.html)
- [Erlang Version Requirements | RabbitMQ](https://www.rabbitmq.com/docs/which-erlang)
- [esl-erlang bionic arm64 packages (cloudamqp/packagecloud) — max OTP 24.x](https://packagecloud.io/cloudamqp/erlang)
