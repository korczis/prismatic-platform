+++
title = "Resolver"
weight = 50

[extra]
description = "A function that determines how to fetch or compute data for a specific field in a GraphQL schema or API endpoint, bridging the gap between client requests and data sources."
category = "api"
related_terms = ["query", "schema", "scope", "storage-adapter", "server"]
tags = ["resolver", "graphql", "api", "data-fetching", "absinthe", "elixir"]
status = "active"
author = "Tomas Korcak (korczis)"
reading_time = "5 min"
difficulty = "intermediate"
quality_score = 83
platforms = ["Prismatic Platform", "BEAM/OTP"]
key_takeaway = "Resolvers map API field requests to data source operations, with Prismatic Platform's auto-introspecting API using module introspection as an implicit resolver mechanism."
date_created = "2026-02-24"
date_modified = "2026-02-24"
keywords = ["Resolver", "GraphQL", "API", "data fetching", "glossary", "Prismatic Platform"]
image = "/images/sections/glossary.png"
image_alt = "Resolver - Prismatic Platform"
word_count = 860
see_also = ["capabilities", "architecture"]
+++

## Definition

A **resolver** is a function responsible for returning the data for a specific field in an API response. In GraphQL, every field in the schema has a corresponding resolver function that knows how to fetch or compute the field's value. Resolvers form the execution layer between the schema definition (what data is available) and the data sources (where the data lives).

The resolver pattern extends beyond GraphQL. In any API system, something must translate a client's request into actual data retrieval operations. REST controllers, GenServer handlers, and the Prismatic API's dispatch controller all serve as resolvers in this broader sense -- they receive a request specification and return the corresponding data.

## Technical Deep Dive

In Absinthe (Elixir's GraphQL library), resolvers are defined as functions that receive three arguments: the parent object, the field arguments, and the resolution context (which includes the current user, request metadata, and data loaders). Resolvers return `{:ok, value}` or `{:error, message}` tuples following Elixir conventions.

The N+1 problem is the primary performance challenge with resolvers. When a list query resolves N items, and each item has a field that requires a separate database query, the total becomes 1 + N queries. Dataloader (a batching library) solves this by collecting field resolution requests and executing them in batches.

Prismatic API's auto-introspecting system takes a different approach. Instead of explicit resolver definitions, it discovers public functions on Prismatic facade modules at boot time and generates resolver-like dispatch logic automatically. The `DispatchController` acts as a universal resolver that maps `{app, action}` tuples to `module.function(args)` calls.

## Usage in Prismatic Platform

The API gateway's dispatch mechanism functions as an auto-generated resolver layer. When a request arrives at `/api/v1/:app/:action`, the controller looks up the registered module and function in the ETS-cached endpoint registry, validates parameters against the discovered typespec, and calls the function. The function return value is serialized to JSON and returned to the client.

For OSINT tool execution via the API, each tool's `search/2` or `run/2` function acts as a resolver that translates tool-specific parameters into external API calls and returns structured results.

## Code Examples

```elixir
defmodule PrismaticApi.Resolver do
  @moduledoc """
  Generic resolver that dispatches API requests to discovered modules.
  Auto-discovered from Prismatic* facade modules at boot time.
  """

  alias PrismaticApi.EndpointRegistry

  @spec resolve(String.t(), String.t(), map()) :: {:ok, term()} | {:error, term()}
  def resolve(app, action, params) do
    with {:ok, endpoint} <- EndpointRegistry.lookup(app, action),
         {:ok, args} <- validate_params(endpoint, params),
         {:ok, result} <- safe_apply(endpoint.module, endpoint.function, args) do
      {:ok, result}
    end
  end

  defp validate_params(%{param_specs: specs}, params) do
    validated =
      Enum.reduce_while(specs, {:ok, []}, fn {name, type}, {:ok, acc} ->
        case Map.fetch(params, to_string(name)) do
          {:ok, value} -> {:cont, {:ok, acc ++ [cast(value, type)]}}
          :error -> {:halt, {:error, {:missing_param, name}}}
        end
      end)

    validated
  end

  defp safe_apply(module, function, args) do
    try do
      result = apply(module, function, args)
      {:ok, result}
    rescue
      error -> {:error, Exception.message(error)}
    end
  end

  defp cast(value, :string), do: to_string(value)
  defp cast(value, :integer), do: String.to_integer(value)
  defp cast(value, _), do: value
end
```

## Best Practices

1. **Keep resolvers thin** -- resolvers should delegate to business logic modules, not contain domain logic themselves.
2. **Use batching for related data** -- Dataloader or manual batching prevents N+1 query patterns in nested field resolution.
3. **Return typed results** -- `{:ok, value}` and `{:error, reason}` tuples provide consistent error handling.
4. **Validate inputs early** -- parameter validation in the resolver prevents invalid data from reaching business logic.
5. **Log resolution metrics** -- track resolver execution time to identify slow fields and optimization opportunities.

## Related Terms

- [Query](@/glossary/query.md) -- the request specification that resolvers process
- [Schema](@/glossary/schema.md) -- the type definitions that resolvers implement
- **Scope** -- authorization context available to resolvers
- **Storage Adapter** -- the data access layer resolvers delegate to

## See Also

- [Prismatic API](/architecture/) -- auto-introspecting resolver system
- [Absinthe Documentation](https://hexdocs.pm/absinthe/)

---

## Connect & Contribute

**Created by [Tomas Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
