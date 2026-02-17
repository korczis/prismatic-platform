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

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](../ghl/README.md)
