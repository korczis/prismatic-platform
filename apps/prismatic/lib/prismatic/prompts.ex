defmodule Prismatic.Prompts do
  @moduledoc """
  Main API for the Prismatic Prompt Library.

  Provides a unified interface for managing prompts, variants, fragments, and overlays
  using the Prismatic Storage trait system for multi-backend persistence.

  ## Features

  - Multi-backend storage (ETS, Ecto, Meilisearch, KuzuDB)
  - Version management and audit trails
  - Fragment composition and overlay systems
  - Advanced search and querying capabilities
  - Telemetry and monitoring integration
  - Automatic validation and indexing

  ## Examples

      # Create a new prompt
      prompt = %Prompt{
        id: "user-onboarding-v1",
        name: "User Onboarding",
        content: "Welcome to our platform! Let's get you started...",
        status: :active,
        category: "onboarding"
      }

      {:ok, saved_prompt} = Prompts.put(prompt)

      # Retrieve a prompt
      {:ok, prompt} = Prompts.get("user-onboarding-v1")

      # Search prompts
      {:ok, results} = Prompts.search("onboarding", category: "onboarding")

      # List all prompts
      {:ok, all_prompts} = Prompts.list()
  """

  alias Prismatic.Prompts.Core.Types.{Fragment, Overlay, Prompt}
  alias Prismatic.Prompts.Storage.PrismaticAdapter

  @doc """
  Get the configured storage adapter.
  """
  @spec adapter() :: term()
  def adapter do
    Application.get_env(:prismatic, :prompt_storage_adapter, PrismaticAdapter)
  end

  @doc """
  Store a prompt in the library.

  ## Options

  - `:validate` - Whether to validate the prompt before storing (default: true)
  - `:index` - Whether to index the prompt for search (default: true)
  - `:relationships` - Whether to store relationship data (default: true)

  ## Examples

      prompt = %Prompt{
        id: "welcome-message",
        name: "Welcome Message",
        content: "Hello {{user_name}}, welcome to {{platform_name}}!",
        status: :active
      }

      {:ok, stored_prompt} = Prompts.put(prompt)
  """
  @spec put(Prompt.t(), keyword()) :: {:ok, Prompt.t()} | {:error, term()}
  def put(%Prompt{} = prompt, opts \\ []) do
    adapter().put(prompt, opts)
  end

  @doc """
  Retrieve a prompt by ID.

  ## Examples

      {:ok, prompt} = Prompts.get("welcome-message")
      {:error, :not_found} = Prompts.get("nonexistent")
  """
  @spec get(String.t()) :: {:ok, Prompt.t()} | {:error, term()}
  def get(id) when is_binary(id) do
    adapter().get(id)
  end

  @doc """
  Delete a prompt from the library.

  ## Examples

      :ok = Prompts.delete("welcome-message")
      {:error, :not_found} = Prompts.delete("nonexistent")
  """
  @spec delete(String.t()) :: :ok | {:error, term()}
  def delete(id) when is_binary(id) do
    adapter().delete(id)
  end

  @doc """
  List all prompts in the library.

  ## Options

  - `:limit` - Maximum number of prompts to return
  - `:offset` - Number of prompts to skip
  - `:filter` - Filter criteria
  - `:sort` - Sort order

  ## Examples

      {:ok, all_prompts} = Prompts.list()
      {:ok, recent_prompts} = Prompts.list(limit: 10, sort: {:created_at, :desc})
  """
  @spec list(keyword()) :: {:ok, [Prompt.t()]} | {:error, term()}
  def list(opts \\ []) do
    adapter().list(opts)
  end

  @doc """
  Search prompts by query and filters.

  ## Examples

      {:ok, results} = Prompts.search("onboarding")
      {:ok, results} = Prompts.search("welcome", category: "user", status: :active)
  """
  @spec search(String.t(), keyword()) :: {:ok, [Prompt.t()]} | {:error, term()}
  def search(query, filters \\ []) do
    adapter().search(query, filters)
  end

  @doc """
  Get all versions of a prompt.

  ## Examples

      {:ok, versions} = Prompts.get_versions("welcome-message")
  """
  @spec get_versions(String.t()) :: {:ok, [Prompt.t()]} | {:error, term()}
  def get_versions(id) when is_binary(id) do
    adapter().get_versions(id)
  end

  @doc """
  Get prompts by category.

  ## Examples

      {:ok, onboarding_prompts} = Prompts.get_by_category("onboarding")
  """
  @spec get_by_category(String.t()) :: {:ok, [Prompt.t()]} | {:error, term()}
  def get_by_category(category) when is_binary(category) do
    adapter().get_by_category(category)
  end

  @doc """
  Get prompts by status.

  ## Examples

      {:ok, active_prompts} = Prompts.get_by_status(:active)
      {:ok, draft_prompts} = Prompts.get_by_status(:draft)
  """
  @spec get_by_status(atom()) :: {:ok, [Prompt.t()]} | {:error, term()}
  def get_by_status(status) when is_atom(status) do
    adapter().get_by_status(status)
  end

  @doc """
  Get prompts by tags.

  ## Examples

      {:ok, marketing_prompts} = Prompts.get_by_tags(["marketing", "email"])
  """
  @spec get_by_tags([String.t()]) :: {:ok, [Prompt.t()]} | {:error, term()}
  def get_by_tags(tags) when is_list(tags) do
    adapter().get_by_tags(tags)
  end

  # Fragment Management

  @doc """
  Store a fragment in the library.

  ## Examples

      fragment = %Fragment{
        id: "greeting-fragment",
        name: "Standard Greeting",
        content: "Hello {{user_name}}",
        type: :text
      }

      {:ok, stored_fragment} = Prompts.put_fragment(fragment)
  """
  @spec put_fragment(Fragment.t(), keyword()) :: {:ok, Fragment.t()} | {:error, term()}
  def put_fragment(%Fragment{} = fragment, opts \\ []) do
    adapter().put_fragment(fragment, opts)
  end

  @doc """
  Retrieve a fragment by ID.

  ## Examples

      {:ok, fragment} = Prompts.get_fragment("greeting-fragment")
  """
  @spec get_fragment(String.t()) :: {:ok, Fragment.t()} | {:error, term()}
  def get_fragment(id) when is_binary(id) do
    adapter().get_fragment(id)
  end

  @doc """
  List all fragments.

  ## Examples

      {:ok, all_fragments} = Prompts.list_fragments()
      {:ok, text_fragments} = Prompts.list_fragments(type: :text)
  """
  @spec list_fragments(keyword()) :: {:ok, [Fragment.t()]} | {:error, term()}
  def list_fragments(opts \\ []) do
    adapter().list_fragments(opts)
  end

  # Overlay Management

  @doc """
  Store an overlay in the library.

  ## Examples

      overlay = %Overlay{
        id: "spanish-overlay",
        name: "Spanish Translation",
        base_prompt_id: "welcome-message",
        modifications: %{
          content: "¡Hola {{user_name}}, bienvenido a {{platform_name}}!"
        }
      }

      {:ok, stored_overlay} = Prompts.put_overlay(overlay)
  """
  @spec put_overlay(Overlay.t(), keyword()) :: {:ok, Overlay.t()} | {:error, term()}
  def put_overlay(%Overlay{} = overlay, opts \\ []) do
    adapter().put_overlay(overlay, opts)
  end

  @doc """
  Retrieve an overlay by ID.

  ## Examples

      {:ok, overlay} = Prompts.get_overlay("spanish-overlay")
  """
  @spec get_overlay(String.t()) :: {:ok, Overlay.t()} | {:error, term()}
  def get_overlay(id) when is_binary(id) do
    adapter().get_overlay(id)
  end

  @doc """
  Apply an overlay to a prompt.

  ## Examples

      {:ok, modified_prompt} = Prompts.apply_overlay("welcome-message", "spanish-overlay")
  """
  @spec apply_overlay(String.t(), String.t()) :: {:ok, Prompt.t()} | {:error, term()}
  def apply_overlay(prompt_id, overlay_id) when is_binary(prompt_id) and is_binary(overlay_id) do
    adapter().apply_overlay(prompt_id, overlay_id)
  end

  # Health and Monitoring

  @doc """
  Check the health of the prompt storage system.

  ## Examples

      {:ok, status} = Prompts.health_check()
      # %{
      #   status: :healthy,
      #   adapters: %{
      #     cache: :healthy,
      #     database: :healthy,
      #     search: :healthy,
      #     graph: :healthy
      #   },
      #   metrics: %{
      #     total_prompts: 1247,
      #     total_fragments: 89,
      #     total_overlays: 23
      #   }
      # }
  """
  @spec health_check() :: {:ok, map()} | {:error, term()}
  def health_check do
    adapter().health_check()
  end

  @doc """
  Get system metrics and statistics.

  ## Examples

      {:ok, metrics} = Prompts.metrics()
  """
  @spec metrics() :: {:ok, map()} | {:error, term()}
  def metrics do
    adapter().metrics()
  end

  # Utility Functions

  @doc """
  Validate a prompt structure.

  ## Examples

      :ok = Prompts.validate(prompt)
      {:error, errors} = Prompts.validate(invalid_prompt)
  """
  @spec validate(Prompt.t()) :: :ok | {:error, [String.t()]}
  def validate(%Prompt{} = prompt) do
    adapter().validate_prompt(prompt)
  end

  @doc """
  Export prompts to various formats.

  ## Supported Formats

  - `:json` - JSON format
  - `:yaml` - YAML format
  - `:toml` - TOML format with front-matter
  - `:csv` - CSV format for tabular data

  ## Examples

      {:ok, json_data} = Prompts.export(:json)
      {:ok, yaml_data} = Prompts.export(:yaml, filter: [category: "onboarding"])
  """
  @spec export(atom(), keyword()) :: {:ok, String.t()} | {:error, term()}
  def export(format, opts \\ []) do
    case list(opts) do
      {:ok, prompts} ->
        do_export(prompts, format)

      error ->
        error
    end
  end

  @doc """
  Import prompts from various formats.

  ## Examples

      {:ok, imported_count} = Prompts.import(json_data, :json)
      {:ok, imported_count} = Prompts.import(yaml_data, :yaml, validate: true)
  """
  @spec import(String.t(), atom(), keyword()) :: {:ok, integer()} | {:error, term()}
  def import(data, format, opts \\ []) do
    with {:ok, prompts} <- parse_import_data(data, format) do
      import_prompts(prompts, opts)
    end
  end

  # Private Functions

  defp do_export(prompts, :json) do
    case Jason.encode(prompts, pretty: true) do
      {:ok, json} -> {:ok, json}
      {:error, reason} -> {:error, {:json_encode_error, reason}}
    end
  end

  defp do_export(_prompts, :yaml) do
    {:error,
     {:dependency_missing,
      "YamlElixir library not available. Add {:yaml_elixir, \"~> 2.9\"} to deps to enable YAML export."}}
  end

  defp do_export(prompts, :toml) do
    # Convert to TOML format with front-matter style
    toml_content =
      Enum.map_join(prompts, "\n\n", &prompt_to_toml/1)

    {:ok, toml_content}
  end

  defp do_export(_prompts, :csv) do
    {:error,
     {:dependency_missing,
      "CSV library not available. Add {:csv, \"~> 3.2\"} to deps to enable CSV export."}}
  end

  defp do_export(_prompts, format) do
    {:error, {:unsupported_format, format}}
  end

  defp prompt_to_toml(%Prompt{} = prompt) do
    """
    [#{prompt.id}]
    title = "#{prompt.title}"
    description = "#{prompt.description || ""}"
    content = '''
    #{prompt.content}
    '''
    status = "#{prompt.status}"
    tags = #{inspect(prompt.tags || [])}
    created_at = "#{prompt.created_at}"
    updated_at = "#{prompt.updated_at}"
    """
  end

  defp parse_import_data(data, :json) do
    case Jason.decode(data) do
      {:ok, parsed} -> {:ok, parsed}
      {:error, reason} -> {:error, {:json_decode_error, reason}}
    end
  end

  defp parse_import_data(_data, :yaml) do
    {:error,
     {:dependency_missing,
      "YamlElixir library not available. Add {:yaml_elixir, \"~> 2.9\"} to deps to enable YAML import."}}
  end

  defp parse_import_data(_data, :toml) do
    {:error,
     {:dependency_missing,
      "Toml library not available. Add {:toml, \"~> 0.7\"} to deps to enable TOML import."}}
  end

  defp parse_import_data(_data, format) do
    {:error, {:unsupported_format, format}}
  end

  defp import_prompts(prompts, opts) do
    validate = Keyword.get(opts, :validate, true)

    results =
      prompts
      |> Enum.map(&convert_to_prompt/1)
      |> Enum.map(&put(&1, validate: validate))

    successes = Enum.count(results, &match?({:ok, _}, &1))
    {:ok, successes}
  end

  defp convert_to_prompt(data) when is_map(data) do
    struct(Prompt, data)
  end

  defp convert_to_prompt(data) do
    {:error, {:invalid_prompt_data, data}}
  end
end
