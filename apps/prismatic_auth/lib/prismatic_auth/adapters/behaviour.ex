defmodule PrismaticAuth.Adapters.Behaviour do
  @moduledoc """
  Behaviour for authorization storage adapters.

  ## Absorption Origin

  Absorbed from casbin-ex adapter pattern. Enables pluggable storage
  backends for policies and role groupings.

  ## Implementing an Adapter

      defmodule MyAdapter do
        @behaviour PrismaticAuth.Adapters.Behaviour

        @impl true
        def init(opts) do
          {:ok, %{table: Keyword.get(opts, :table)}}
        end

        @impl true
        def load_policies(state) do
          policies = fetch_from_database(state.table)
          {:ok, policies, state}
        end

        # ... implement other callbacks
      end

  """

  @type state :: term()
  @type policy :: [String.t()]
  @type policy_type :: atom()
  @type grouping :: [String.t()]
  @type group_type :: atom()

  @doc """
  Initialize the adapter with options.
  """
  @callback init(opts :: keyword()) :: {:ok, state()} | {:error, term()}

  @doc """
  Load all policies from storage.
  """
  @callback load_policies(state()) ::
              {:ok, %{policy_type() => [policy()]}, state()} | {:error, term()}

  @doc """
  Save a policy to storage.
  """
  @callback save_policy(policy_type(), policy(), state()) ::
              {:ok, state()} | {:error, term()}

  @doc """
  Delete a policy from storage.
  """
  @callback delete_policy(policy_type(), policy(), state()) ::
              {:ok, state()} | {:error, term()}

  @doc """
  Load all role groupings from storage.
  """
  @callback load_groupings(state()) ::
              {:ok, %{group_type() => [grouping()]}, state()} | {:error, term()}

  @doc """
  Save a role grouping to storage.
  """
  @callback save_grouping(group_type(), grouping(), state()) ::
              {:ok, state()} | {:error, term()}

  @doc """
  Delete a role grouping from storage.
  """
  @callback delete_grouping(group_type(), grouping(), state()) ::
              {:ok, state()} | {:error, term()}

  @doc """
  Clear all policies and groupings.
  """
  @callback clear_all(state()) :: {:ok, state()} | {:error, term()}

  @optional_callbacks [load_policies: 1, load_groupings: 1]
end
