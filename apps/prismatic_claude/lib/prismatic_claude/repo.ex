defmodule PrismaticClaude.Repo do
  @moduledoc """
  Placeholder repository for session-context queries — not yet implemented.

  `PrismaticClaude.SessionContext.QueryEngine` and its fluent `Query` builder were
  written against an Ecto-style repository that was never wired into the umbrella
  (no adapter, no `ecto_repos` registration, no supervision). Until a real backing
  store is configured, this module provides the minimal API surface those callers
  expect and returns graceful empty/zero results so compilation and runtime stay
  warning-free and crash-free.

  This is deliberately NOT `use Ecto.Repo` — that would require a configured adapter
  and a supervised connection pool. Queries are accepted and ignored; results are
  the safe empty case (`[]` for fetches, `0` for aggregates).
  """

  @doc """
  Run a query and return matching rows.

  Placeholder implementation: always returns an empty list because no backing
  store is configured. The `query` is accepted for API compatibility but ignored,
  so there is no real (and no unbounded) result set to limit.
  """
  @spec all(any(), keyword()) :: []
  def all(_query, _opts \\ []), do: []

  @doc """
  Aggregate over a query (e.g. `:count`) and return a scalar.

  Placeholder implementation: always returns `0` because no backing store is
  configured. The `query`, `aggregate` kind, and optional `field` are accepted
  for API compatibility but ignored.

  ## Examples

      iex> PrismaticClaude.Repo.aggregate(:any_query, :count)
      0
  """
  @spec aggregate(any(), atom(), atom() | nil) :: non_neg_integer()
  def aggregate(_query, _aggregate, _field \\ nil), do: 0
end
