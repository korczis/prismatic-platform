defmodule PrismaticApi do
  @moduledoc """
  Auto-introspecting REST API for the Prismatic Platform.

  Automatically discovers all public functions across Prismatic facade modules
  via Elixir introspection and exposes them as a fully documented OpenAPI 3.0
  REST API. Zero manual configuration per module.

  ## Architecture

  - **Discovery Engine**: Scans modules at boot via `Code.fetch_docs/1`,
    `Code.Typespec.fetch_specs/1`, and `Module.__info__/1`
  - **Type Mapper**: Converts Elixir @spec ASTs to OpenAPI schemas
  - **Generic Dispatch**: Single controller routes requests to discovered functions
  - **OpenAPI Spec**: Auto-generated from introspection data

  ## URL Pattern

      /api/v1/:app/:action

  Examples:
  - `GET /api/v1/storage/list_adapter_names`
  - `POST /api/v1/perimeter/discover`
  - `GET /api/v1/labs/supported_lab_types`

  ## Standalone Endpoint

  Runs on port 4004, fully isolated from PrismaticWeb (port 4000).
  """

  alias PrismaticApi.Discovery.Registry

  @doc """
  Returns the count of discovered API endpoints.
  """
  @spec endpoint_count() :: non_neg_integer()
  def endpoint_count do
    Registry.count()
  end

  @doc """
  Returns all discovered endpoint definitions.
  """
  @spec endpoints() :: [map()]
  def endpoints do
    Registry.all_endpoints()
  end

  @doc """
  Looks up a specific endpoint by app name and action.
  """
  @spec lookup(String.t(), String.t()) :: {:ok, map()} | {:error, :not_found}
  def lookup(app_name, action_name) do
    Registry.lookup(app_name, action_name)
  end

  @doc """
  Triggers a rescan of all facade modules.
  """
  @spec rescan() :: :ok
  def rescan do
    Registry.rescan()
  end
end
