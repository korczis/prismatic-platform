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

asdf is the version manager that ensures consistent runtime versions across all Prismatic Platform development environments. It manages Elixir, Erlang, Node.js, and other tool versions through a single interface, using a `.tool-versions` file that is committed to the repository to guarantee all developers and CI systems use identical versions.

The Prismatic Platform's `.tool-versions` file specifies exact versions for Elixir (1.19+), Erlang (27+), and Node.js (used for asset compilation), eliminating the "works on my machine" problem. When a developer clones the repository and runs `asdf install`, they get exactly the same runtime versions as every other developer and the CI/CD pipeline.

asdf's plugin system supports hundreds of tools and runtimes, making it a universal version manager that replaces tool-specific managers like nvm, rbenv, and kerl with a single, consistent interface.

## Key Features

- **Multi-Runtime**: Single tool for Elixir, Erlang, Node.js, Rust, and 500+ plugins
- **Project-Local Versions**: `.tool-versions` file for per-project version pinning
- **Plugin System**: Extensible with community-maintained plugins
- **Shims**: Transparent version switching based on current directory
- **Legacy Support**: Reads `.nvmrc`, `.ruby-version`, and similar files
- **Global/Local**: Global defaults with per-directory overrides

## Platform Integration

asdf ensures consistent tool versions across all development environments.

```bash
# .tool-versions - Prismatic Platform
erlang 27.0
elixir 1.19.0-otp-27
nodejs 20.11.0

# Installation
asdf plugin add erlang
asdf plugin add elixir
asdf install

# Version verification
asdf current
# erlang  27.0     (set by /path/to/prismatic-platform/.tool-versions)
# elixir  1.19.0   (set by /path/to/prismatic-platform/.tool-versions)
```

## Configuration

```bash
# ~/.asdfrc - asdf configuration
legacy_version_file = yes
use_release_candidates = no
always_keep_download = no

# Plugin-specific vars
export KERL_BUILD_DOCS=yes
export KERL_INSTALL_HTMLDOCS=no
```

## Related Technologies

- [Elixir](@/technologies/elixir.md) - Managed by asdf-elixir plugin
- [Erlang/OTP](@/technologies/erlang-otp.md) - Managed by asdf-erlang plugin
- [Git](@/technologies/git.md) - `.tool-versions` versioned in Git

## Related Apps

- All Prismatic Platform development uses asdf-managed runtimes
