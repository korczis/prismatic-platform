+++
title = "asdf"
weight = 92
[extra]
category = "tools"
description = "Extendable version manager supporting multiple language runtimes through a plugin system"
url = "https://asdf-vm.com"
version = "0.14+"
icon = "asdf"
color = "purple"
+++

## Overview

asdf is the version manager that ensures consistent runtime versions across all Prismatic Platform development environments. It manages [Elixir](@/technologies/elixir.md), [Erlang/OTP](@/technologies/erlang-otp.md), Node.js, and other tool versions through a single interface, using a `.tool-versions` file that is committed to the repository to guarantee all developers and CI systems use identical versions.

The Prismatic Platform's `.tool-versions` file specifies exact versions for Elixir (1.19+), Erlang (27+), and Node.js (used for [TailwindCSS](@/technologies/tailwindcss.md) asset compilation and the promo site build tooling). When a developer clones the repository and runs `asdf install`, they get exactly the same runtime versions as every other developer and the CI/CD pipeline, eliminating the "works on my machine" problem entirely.

asdf's plugin system supports hundreds of tools and runtimes, making it a universal version manager that replaces tool-specific managers like nvm, rbenv, and kerl with a single, consistent interface. For the Prismatic Platform, this means one tool manages both the Erlang VM compilation and the Node.js version for frontend tooling, with consistent shim-based version switching that activates automatically when entering the project directory.

## Key Features

- **Multi-Runtime**: Single tool for Elixir, Erlang, Node.js, Rust, and 500+ community plugins
- **Project-Local Versions**: `.tool-versions` file for per-project version pinning, committed to [Git](@/technologies/git.md)
- **Plugin System**: Extensible with community-maintained plugins for virtually any runtime or tool
- **Shims**: Transparent version switching based on the current directory -- no manual `source` or `use` commands
- **Legacy Support**: Reads `.nvmrc`, `.ruby-version`, and similar files for compatibility with other tools
- **Global/Local**: Global default versions with per-directory overrides for multi-project workflows
- **CI Integration**: `.tool-versions` is read by CI pipelines to install exact versions, ensuring build reproducibility

## Platform Integration

asdf ensures consistent tool versions across all development environments. The `.tool-versions` file pins every runtime used by the platform.

```bash
# .tool-versions - Prismatic Platform
erlang 27.0
elixir 1.19.0-otp-27
nodejs 20.11.0
```

Developer setup is a single command after cloning:

```bash
# One-time plugin installation
asdf plugin add erlang https://github.com/asdf-vm/asdf-erlang.git
asdf plugin add elixir https://github.com/asdf-vm/asdf-elixir.git
asdf plugin add nodejs https://github.com/asdf-vm/asdf-nodejs.git

# Install all pinned versions
asdf install

# Verify versions match the platform requirements
asdf current
# erlang  27.0     (set by /path/to/prismatic-platform/.tool-versions)
# elixir  1.19.0   (set by /path/to/prismatic-platform/.tool-versions)
# nodejs  20.11.0  (set by /path/to/prismatic-platform/.tool-versions)
```

In [GitLab CI/CD](@/technologies/gitlab-ci.md), the same `.tool-versions` file drives the CI environment setup, ensuring the build uses identical versions:

```yaml
# .gitlab-ci.yml excerpt
before_script:
  - asdf install
  - mix local.hex --force
  - mix local.rebar --force
  - mix deps.get
```

## Configuration

asdf is configured through `~/.asdfrc` for global settings and environment variables for plugin-specific build options.

```bash
# ~/.asdfrc - asdf configuration
legacy_version_file = yes
use_release_candidates = no
always_keep_download = no
```

Erlang compilation requires specific build flags to ensure OTP documentation and the required SSL support are included:

```bash
# Environment variables for Erlang compilation
export KERL_BUILD_DOCS=yes
export KERL_INSTALL_HTMLDOCS=no
export KERL_CONFIGURE_OPTIONS="--without-javac --with-ssl=$(brew --prefix openssl@3)"
```

## Best Practices

- **Always commit `.tool-versions`** -- this is the single source of truth for runtime versions across the team
- **Pin exact versions** -- use `1.19.0-otp-27` not `1.19` to prevent subtle behavior differences across environments
- **Update versions in a dedicated commit** -- runtime version changes can have wide-ranging effects; isolate them from feature work
- **Set `KERL_BUILD_DOCS=yes`** -- ensures `h` and `i` helpers work in IEx for Erlang modules
- **Use `asdf reshim`** after installing new global packages -- Elixir escripts and [mix](@/glossary/mix.md) archives need their shims regenerated
- **Test after version upgrades** -- run the full `mix test` suite after any Elixir or Erlang version bump to catch compatibility issues

## Related Technologies

- [Elixir](@/technologies/elixir.md) - Primary language runtime managed by asdf-elixir plugin
- [Erlang/OTP](@/technologies/erlang-otp.md) - VM runtime managed by asdf-erlang plugin
- [Git](@/technologies/git.md) - `.tool-versions` versioned in the repository
- [Docker](@/technologies/docker.md) - Docker images pin runtime versions independently of asdf

## Related Apps

- All Prismatic Platform development uses asdf-managed runtimes
- [prismatic_web](@/apps/prismatic-web.md) - Requires Node.js for asset compilation
