defmodule PrismaticClaude.ResourceRegistry.Tables do
  @moduledoc """
  Single compile-time source of truth for ResourceRegistry resource types and ETS tables.

  The `resource_type -> ets_table` mapping is declared once, as data. The lookup function
  clauses, the type list, and the table list are then **generated at compile time** from
  that single map. The registry, the reconciler, and any future consumer all read from
  here, so the three modules can never drift apart (the duplication that previously caused
  divergent table names and id rules).

  To add a resource type, add one line to `@mapping` — `table_for/1`, `types/0`, `tables/0`
  and the validity guard follow automatically.
  """

  # Canonical, ordered mapping. The only place table names are written.
  @mapping [
    agent: :prismatic_claude_agents,
    command: :prismatic_claude_commands,
    policy: :prismatic_claude_policies,
    workflow: :prismatic_claude_workflows,
    session: :prismatic_claude_sessions,
    metadata: :prismatic_claude_metadata
  ]

  @types Keyword.keys(@mapping)
  @tables Keyword.values(@mapping)

  @type resource_type :: :agent | :command | :policy | :workflow | :session | :metadata

  @doc """
  Guard-safe check that an atom is a known resource type.

  ## Examples

      iex> require PrismaticClaude.ResourceRegistry.Tables, as: Tables
      iex> Tables.is_resource_type(:agent)
      true
  """
  defguard is_resource_type(type) when type in @types

  @doc "All resource type atoms, in canonical order."
  @spec types() :: [resource_type()]
  def types, do: @types

  @doc "All ETS table names, in canonical order."
  @spec tables() :: [atom()]
  def tables, do: @tables

  @doc "True when `type` is a known resource type (function form, usable outside guards)."
  @spec valid_type?(term()) :: boolean()
  def valid_type?(type), do: type in @types

  @doc """
  ETS table name for a resource type, or `nil` for an unknown type.

  Clauses below are generated at compile time — one per entry in `@mapping`.

  ## Examples

      iex> PrismaticClaude.ResourceRegistry.Tables.table_for(:agent)
      :prismatic_claude_agents

      iex> PrismaticClaude.ResourceRegistry.Tables.table_for(:bogus)
      nil
  """
  @spec table_for(atom()) :: atom() | nil
  for {type, table} <- @mapping do
    def table_for(unquote(type)), do: unquote(table)
  end

  def table_for(_unknown), do: nil

  @doc "True when every known ETS table currently exists."
  @spec all_present?() :: boolean()
  def all_present? do
    Enum.all?(@tables, fn table -> :ets.whereis(table) != :undefined end)
  end
end
