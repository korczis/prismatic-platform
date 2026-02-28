+++
title = "Getting Started"
template = "base.html"
+++

# Getting Started with Prismatic

This guide will help you set up the Prismatic Platform locally for development and testing.

## Prerequisites

- **Elixir**: 1.17+
- **Erlang/OTP**: 26+
- **PostgreSQL**: 15+
- **Redis**: 7+
- **Meilisearch**: 1.5+

## Installation

1. **Clone the repository**:

   ```bash
   git clone https://github.com/korczis/prismatic-platform.git
   cd prismatic-platform
   ```

2. **Install dependencies**:

   ```bash
   mix deps.get
   ```

3. **Setup databases**:

   ```bash
   mix setup
   ```

4. **Start the platform**:

   ```bash
   mix phx.server
   ```

## First Steps

Once the platform is running, you can interact with the Supreme Command via the IEx shell:

```elixir
iex> Prismatic.SupremeCommand.status()
:operational
```

Check the [Architecture](@/architecture.md) section to understand the system topology.

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](../../../docs/ghl/README.md)
