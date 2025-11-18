defmodule Prismatic.Prompts.Storage.Adapter do
  @moduledoc """
  Behavior defining the storage adapter interface for the Prompt Library.

  Storage adapters provide pluggable backends for prompt persistence,
  enabling flexibility in storage mechanisms while maintaining a consistent API.

  ## Callbacks

  All adapters must implement:
  - CRUD operations for prompts and fragments
  - Version management with immutable history
  - Search and listing with filtering
  - Diff computation between versions

  ## Implementation Example

      defmodule MyCustomAdapter do
        @behaviour Prismatic.Prompts.Storage.Adapter

        @impl true
        @spec get(term(), term()) :: term()
        def get(id, opts \\ []) do
          # Implementation
        end

        # ... other callbacks
      end

  """

  alias Prismatic.Prompts.Core.Types

  @typedoc "Storage operation options"
  @type opts :: keyword()

  @typedoc "Filter criteria for list operations"
  @type filter :: %{
          optional(:tags) => [String.t()],
          optional(:status) => [atom()],
          optional(:audience) => [String.t()],
          optional(:search) => String.t()
        }

  @typedoc "Diff result between two versions"
  @type diff :: %{
          added: [String.t()],
          removed: [String.t()],
          changed: [%{line: integer(), old: String.t(), new: String.t()}]
        }

  @doc """
  Retrieves a prompt by ID.

  ## Options
  - `:version` - Specific version to retrieve (default: latest)
  - `:include_metadata` - Include full metadata (default: true)

  ## Examples

      {:ok, prompt} = MyAdapter.get("my-prompt")
      {:ok, prompt} = MyAdapter.get("my-prompt", version: "1.0.0")

  """
  @callback get(id :: String.t(), opts) :: {:ok, Types.Prompt.t()} | {:error, :not_found | term()}

  @doc """
  Stores a prompt.

  Creates a new prompt or updates an existing one. For updates,
  creates a new version while preserving history.
  """
  @callback put(prompt :: Types.Prompt.t(), opts) :: {:ok, Types.Prompt.t()} | {:error, term()}

  @doc """
  Lists prompts with optional filtering.

  ## Options
  - `:filter` - Filter criteria
  - `:limit` - Maximum number of results
  - `:offset` - Pagination offset

  """
  @callback list(opts) :: {:ok, [Types.Prompt.t()]} | {:error, term()}

  @doc """
  Retrieves all versions of a prompt.
  """
  @callback versions(id :: String.t(), opts) :: {:ok, [Types.Version.t()]} | {:error, term()}

  @doc """
  Publishes a prompt version, marking it as immutable.
  """
  @callback publish(id :: String.t(), version :: String.t(), opts) ::
              {:ok, Types.Version.t()} | {:error, term()}

  @doc """
  Rolls back a prompt to a previous version.
  """
  @callback rollback(id :: String.t(), version :: String.t(), opts) ::
              {:ok, Types.Prompt.t()} | {:error, term()}

  @doc """
  Computes diff between two versions of a prompt.
  """
  @callback diff(id :: String.t(), from_version :: String.t(), to_version :: String.t(), opts) ::
              {:ok, diff()} | {:error, term()}

  @doc """
  Deletes a prompt and all its versions.

  ## Options
  - `:soft_delete` - Mark as deleted instead of removing (default: false)
  """
  @callback delete(id :: String.t(), opts) :: :ok | {:error, term()}

  @doc """
  Retrieves a fragment by ID.
  """
  @callback get_fragment(id :: String.t(), opts) ::
              {:ok, Types.Fragment.t()} | {:error, :not_found | term()}

  @doc """
  Stores a fragment.
  """
  @callback put_fragment(fragment :: Types.Fragment.t(), opts) ::
              {:ok, Types.Fragment.t()} | {:error, term()}

  @doc """
  Lists fragments with optional filtering.
  """
  @callback list_fragments(opts) :: {:ok, [Types.Fragment.t()]} | {:error, term()}

  @doc """
  Deletes a fragment.
  """
  @callback delete_fragment(id :: String.t(), opts) :: :ok | {:error, term()}

  @doc """
  Health check for the adapter.
  """
  @callback health_check(opts) :: :ok | {:error, term()}

  @doc """
  Returns adapter-specific statistics.
  """
  @callback stats(opts) :: {:ok, map()} | {:error, term()}
end
