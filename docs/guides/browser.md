# Browser Implementation

The browser system in Prismatic is built around a core mixin that provides common functionality,
with specialized implementations for specific use cases.

## Browser Core

The `BrowserCore` mixin provides foundational capabilities:

```elixir
defmodule Prismatic.Browsers.BrowserCore do
  @callback navigate_to(path :: String.t(), selector :: String.t() | nil) :: 
    {:ok, Response.t()} | {:error, term()}
  
  @callback extract_form(selector :: String.t()) ::
    {:ok, map()} | {:error, term()}
    
  @callback submit_form(selector :: String.t(), data :: map()) ::
    {:ok, Response.t()} | {:error, term()}
    
  @callback get_backend() :: module()
end
```

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
