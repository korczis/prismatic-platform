# Distribution Guide

Prismatic uses libcluster for node coordination and Horde for process distribution.

## Registry Setup

```elixir
defmodule Prismatic.BrowserRegistry do
  use Horde.Registry
  
  def start_link(_) do
    Horde.Registry.start_link(__MODULE__, [keys: :unique], name: __MODULE__)
  end

  def register_browser(name, pid) do
    Horde.Registry.register(__MODULE__, {:browser, name}, pid)
  end
end
```

## Supervisor Setup

```elixir
defmodule Prismatic.BrowserSupervisor do
  use Horde.DynamicSupervisor

  def start_link(_) do
    Horde.DynamicSupervisor.start_link(__MODULE__, [], name: __MODULE__)
  end

  def start_browser(name, opts \\ []) do
    spec = {Prismatic.Browsers.Browser, name: name, opts: opts}
    Horde.DynamicSupervisor.start_child(__MODULE__, spec)
  end
end
```

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](../ghl/README.md)
