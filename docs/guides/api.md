# REST API Guide

Prismatic provides a REST API for browser management.

## OpenAPI Specification

```elixir
defmodule Prismatic.API.Schemas do
  require OpenApiSpex
  
  defmodule BrowserRequest do
    OpenApiSpex.schema(%{
      type: :object,
      properties: %{
        backend: %Schema{
          type: :string,
          enum: [:playwright, :crawlee, :tesla, :floki]
        },
        name: %Schema{type: :string},
        options: %Schema{
          type: :object,
          additionalProperties: true
        }
      },
      required: [:backend, :name]
    })
  end
end
```

## Router Configuration

```elixir
defmodule Prismatic.Router do
  use Phoenix.Router
  
  pipeline :api do
    plug :accepts, ["json"]
    plug OpenApiSpex.Plug.PutApiSpec, module: Prismatic.ApiSpec
  end
  
  scope "/api" do
    pipe_through :api
    resources "/browsers", BrowserController, only: [:create, :show, :delete]
  end
end
```

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
