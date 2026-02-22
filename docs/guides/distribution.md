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

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
