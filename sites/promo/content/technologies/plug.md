+++
title = "Plug"
weight = 13
[extra]
category = "web-framework"
description = "Composable middleware specification and connection adapter for Elixir web applications"
url = "https://hexdocs.pm/plug/"
version = "1.16+"
icon = "plug"
color = "blue"
+++

## Overview

Plug is the middleware specification that underpins all HTTP processing in the Prismatic Platform. It defines a common interface for composing modules that transform web requests and responses, enabling the platform to build sophisticated request processing pipelines for authentication, authorization, [rate limiting](@/glossary/rate-limiting.md), and API dispatch.

Every HTTP request entering the Prismatic Platform passes through a series of Plug modules that authenticate the user, validate API keys, enforce rate limits, log [telemetry](@/glossary/telemetry.md) data, and route to the appropriate handler. Plug's composable design means these concerns are cleanly separated and can be reused across the platform's multiple web endpoints.

The [Prismatic API](@/glossary/prismatic-api.md) gateway uses custom Plug modules extensively for its auto-introspecting [REST API](@/glossary/rest-api.md), where plugs handle endpoint discovery, parameter validation, and response formatting in a uniform pipeline.

## Key Features

- **Conn Struct**: Immutable request/response data structure threaded through pipelines
- **Module Plugs**: Reusable middleware modules with init/call callbacks
- **Function Plugs**: Lightweight inline middleware as simple functions
- **Router**: Pattern-matching URL router with pipeline support
- **Adapters**: Cowboy and Bandit HTTP server adapters
- **Testing**: Dedicated test helpers for plug testing

## Platform Integration

Custom plugs handle authentication and API dispatch across the platform.

```elixir
defmodule PrismaticWeb.Plugs.APIAuth do
  @behaviour Plug
  import Plug.Conn

  @impl true
  def init(opts), do: opts

  @impl true
  def call(conn, _opts) do
    with {:ok, token} <- extract_token(conn),
         {:ok, claims} <- verify_token(token) do
      assign(conn, :current_user, claims)
    else
      {:error, _reason} ->
        conn
        |> put_status(:unauthorized)
        |> Phoenix.Controller.json(%{error: "Invalid authentication"})
        |> halt()
    end
  end
end
```

## Configuration

```elixir
# Plug pipeline configuration
pipeline :api do
  plug :accepts, ["json"]
  plug PrismaticWeb.Plugs.APIAuth
  plug PrismaticWeb.Plugs.RateLimiter, max_requests: 100, window_ms: 60_000
end
```

## Related Technologies

- [Phoenix Framework](@/technologies/phoenix.md) - Built on top of Plug
- [JOSE](@/technologies/jose.md) - [JWT](@/glossary/jwt.md) token handling in auth plugs
- [OpenAPI](@/technologies/openapi.md) - API specification validation

## Related Apps

- [prismatic_web](@/apps/prismatic-web.md) - Browser-facing plug pipelines
- [prismatic_api](@/apps/prismatic-api.md) - API plug pipelines
