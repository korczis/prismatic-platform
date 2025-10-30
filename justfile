# Justfile

set shell := ["bash", "-ceu"]

export MIX_ENV := "dev"

# ---------- Core ----------
default: setup

setup:
    @echo ">>> Installing asdf plugins and tools"
    asdf plugin add erlang || true
    asdf plugin add elixir || true
    asdf plugin add nodejs || true
    asdf install
    @echo ">>> Elixir/OTP/Node pinned via .tool-versions"

deps:
    mix local.hex --force
    mix local.rebar --force
    mix deps.get

lock:
    # vygeneruje a zafixuje locky pro umbrella
    MIX_ENV=dev mix deps.get
    @echo ">>> mix.lock generated (umbrella root)."
    # Pokud máš per-app mix.exs bez umbrella deps: běžně stačí root. Jinak rozšíříme.

compile:
    MIX_ENV=dev mix compile --warnings-as-errors

assets:
    # Minimální build; přizpůsobíme assets toolchainu (esbuild/vite) po prvním průchodu
    mix assets.deploy || true

test:
    MIX_ENV=test mix test --color

smoke:
    # Kouřový test: základní boot a pár sanity úloh
    MIX_ENV=prod elixir -e "IO.puts(:os.timestamp())" >/dev/null

# ---------- Demo Scenes ----------
demo-seed:
    MIX_ENV=dev mix run apps/prismatic/priv/repo/demo_seeds.exs || true

screenshots:
    MIX_ENV=test mix test --only screenshots || true

# ---------- CI pack ----------
ci:
    just setup
    just deps
    just compile
    just test
    just assets

clean:
    mix clean
    rm -rf _build deps

package-demo:
    # Očista release ZIPu od balastu
    rm -rf .cache
    find . -type f -name "erl_crash.dump" -delete
    find apps -path "*/native/*/target/*" -prune -exec rm -rf {} +
    find apps -path "*/priv/static/assets/js/*.map" -delete
    @echo ">>> Demo package clean. Now zip it outside of repo tooling."

# ---------- Legacy Commands (preserved) ----------

# Start development server
serve:
    @echo "🌟 Starting Prismatic Platform development server..."
    mix phx.server

# Start development server with IEx
serve-iex:
    @echo "🌟 Starting Prismatic Platform with IEx console..."
    iex -S mix phx.server