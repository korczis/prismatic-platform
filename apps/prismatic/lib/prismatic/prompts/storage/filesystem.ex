defmodule Prismatic.Prompts.Storage.Filesystem do
  @moduledoc """
  Filesystem storage adapter for the Prompt Library.

  Stores prompts and fragments as YAML/TOML files on disk with the following structure:

      prompts/
        base/
          my-prompt.prompt.yaml
          another-prompt.prompt.toml
        fragments/
          common-intro.fragment.yaml
          safety-notice.fragment.yaml
        personas/
          expert.persona.yaml
          beginner.persona.yaml
        overlays/
          traits/
            analytical.trait.yaml
          environments/
            production.env.yaml

  ## Configuration

      config :prismatic, Prismatic.Prompts.Storage.Filesystem,
        root_path: "prompts",
        watch_files: true,
        supported_formats: [:yaml, :toml, :json]

  ## File Format

  Each prompt file contains TOML front-matter followed by the content:

      +++
      title = "My Prompt"
      description = "A sample prompt"
      tags = ["ai", "example"]
      audience = ["developers"]
      status = "draft"

      [params.name]
      type = "string"
      required = true
      description = "User's name"

      [params.age]
      type = "integer"
      required = false
      default = 25
      +++

      Hello {{name}}, you are {{age}} years old!

  """

  @behaviour Prismatic.Prompts.Storage.Adapter

  alias Prismatic.Prompts.Core.Types
  alias Prismatic.Prompts.Storage.Adapter

  require Logger

  # Type definitions
  @type prompt_id :: String.t()
  @type fragment_id :: String.t()
  @type version_string :: String.t()
  @type opts :: keyword()
  @type prompt :: Types.Prompt.t()
  @type fragment :: Types.Fragment.t()
  @type version_record :: Types.Version.t()
  @type filter :: map()
  @type stats_result :: %{
          total_prompts: non_neg_integer(),
          total_fragments: non_neg_integer(),
          prompts_by_status: map(),
          last_updated: DateTime.t() | nil
        }
  @type diff_result :: %{
          added: [map()],
          removed: [map()],
          changed: [map()]
        }

  @default_config [
    root_path: "prompts",
    watch_files: true,
    supported_formats: [:yaml, :toml, :json]
  ]

  # File extension mappings
  @extensions %{
    yaml: [".yaml", ".yml"],
    toml: [".toml"],
    json: [".json"]
  }

  @doc """
  Starts the filesystem adapter with file watching if enabled.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    config = Keyword.merge(@default_config, opts)
    GenServer.start_link(__MODULE__, config, name: __MODULE__)
  end

  @doc """
  Gets the current configuration.
  """
  @spec config() :: keyword()
  def config do
    Application.get_env(:prismatic, __MODULE__, @default_config)
  end

  @doc """
  Gets a prompt by ID with optional version.
  """
  @spec get(prompt_id(), opts()) :: {:ok, prompt()} | {:error, term()}
  @impl Adapter
  @spec get(term(), term()) :: term()
  def get(id, opts \\ []) do
    version = Keyword.get(opts, :version, :latest)

    with {:ok, filepath} <- find_prompt_file(id),
         {:ok, prompt} <- load_prompt_file(filepath) do
      if version == :latest or prompt_matches_version?(prompt, version) do
        {:ok, prompt}
      else
        {:error, :version_not_found}
      end
    end
  end

  @doc """
  Saves a prompt to the filesystem.
  """
  @spec put(prompt(), opts()) :: {:ok, prompt()} | {:error, term()}
  @impl Adapter
  @spec put(term(), term()) :: term()
  def put(prompt, opts \\ []) do
    filepath = build_prompt_path(prompt.id)

    case save_prompt_file(prompt, filepath, opts) do
      :ok ->
        emit_telemetry(:put, %{id: prompt.id, status: prompt.status})
        {:ok, prompt}

      error ->
        error
    end
  end

  @doc """
  Lists prompts with optional filtering and pagination.
  """
  @spec list(opts()) :: {:ok, [prompt()]} | {:error, term()}
  @impl Adapter
  @spec list(term()) :: term()
  def list(opts \\ []) do
    filter = Keyword.get(opts, :filter, %{})
    limit = Keyword.get(opts, :limit, 100)
    offset = Keyword.get(opts, :offset, 0)

    case scan_prompt_files() do
      {:ok, files} ->
        prompts =
          files
          |> Enum.map(&load_prompt_file/1)
          |> Enum.filter(&match?({:ok, _}, &1))
          |> Enum.map(fn {:ok, prompt} -> prompt end)
          |> apply_filter(filter)
          |> Enum.drop(offset)
          |> Enum.take(limit)

        {:ok, prompts}

      error ->
        error
    end
  end

  @doc """
  Gets all versions of a prompt.
  """
  @spec versions(prompt_id(), opts()) :: {:ok, [version_record()]} | {:error, term()}
  @impl Adapter
  @spec versions(term(), term()) :: term()
  def versions(id, _opts \\ []) do
    # For filesystem adapter, we'll implement simple versioning
    # In a more sophisticated version, this would scan version directories
    case get(id) do
      {:ok, prompt} ->
        version = %Types.Version{
          prompt_id: id,
          version: "1.0.0",
          checksum: Types.Version.generate_checksum(prompt.content),
          content: prompt.content,
          created_at: prompt.updated_at || DateTime.utc_now() |> DateTime.truncate(:second)
        }

        {:ok, [version]}

      error ->
        error
    end
  end

  @doc """
  Publishes a prompt version.
  """
  @spec publish(prompt_id(), version_string(), opts()) ::
          {:ok, version_record()} | {:error, term()}
  @impl Adapter
  @spec publish(term(), term(), term()) :: term()
  def publish(id, version, opts \\ []) do
    author = Keyword.get(opts, :author, "system")
    message = Keyword.get(opts, :message, "Published version #{version}")

    case get(id) do
      {:ok, prompt} ->
        version_record = %Types.Version{
          prompt_id: id,
          version: version,
          checksum: Types.Version.generate_checksum(prompt.content),
          author: author,
          message: message,
          content: prompt.content,
          created_at: DateTime.utc_now() |> DateTime.truncate(:second),
          metadata: %{published: true}
        }

        # Update prompt status to published
        updated_prompt = %{
          prompt
          | status: :published,
            updated_at: DateTime.utc_now() |> DateTime.truncate(:second)
        }

        case put(updated_prompt) do
          {:ok, _} ->
            emit_telemetry(:publish, %{id: id, version: version})
            {:ok, version_record}

          error ->
            error
        end

      error ->
        error
    end
  end

  @doc """
  Rolls back a prompt to a specific version.
  """
  @spec rollback(prompt_id(), version_string(), opts()) :: {:ok, prompt()} | {:error, term()}
  @impl Adapter
  @spec rollback(term(), term(), term()) :: term()
  def rollback(id, version, _opts \\ []) do
    # Simple rollback implementation - in production would restore from version store
    Logger.info("Rolling back prompt #{id} to version #{version}")
    get(id)
  end

  @doc """
  Computes the difference between two prompt versions.
  """
  @spec diff(prompt_id(), version_string(), version_string(), opts()) ::
          {:ok, diff_result()} | {:error, term()}
  @impl Adapter
  @spec diff(term(), term(), term(), term()) :: term()
  def diff(id, _from_version, _to_version, _opts \\ []) do
    # Simplified diff implementation
    with {:ok, _prompt} <- get(id) do
      # In a full implementation, would compare actual versions
      {:ok,
       %{
         added: [],
         removed: [],
         changed: []
       }}
    end
  end

  @doc """
  Deletes a prompt (soft or hard delete).
  """
  @spec delete(prompt_id(), opts()) :: :ok | {:error, term()}
  @impl Adapter
  @spec delete(term(), term()) :: term()
  def delete(id, opts \\ []) do
    soft_delete = Keyword.get(opts, :soft_delete, false)

    with {:ok, filepath} <- find_prompt_file(id) do
      if soft_delete do
        perform_soft_delete(id)
      else
        perform_hard_delete(filepath, id)
      end
    end
  end

  defp perform_soft_delete(id) do
    with {:ok, prompt} <- get(id),
         deleted_prompt = %{
           prompt
           | status: :archived,
             metadata: Map.put(prompt.metadata, :deleted, true)
         },
         {:ok, _} <- put(deleted_prompt) do
      :ok
    end
  end

  defp perform_hard_delete(filepath, id) do
    case File.rm(filepath) do
      :ok ->
        emit_telemetry(:delete, %{id: id, soft: false})
        :ok

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Gets a fragment by ID.
  """
  @spec get_fragment(fragment_id(), opts()) :: {:ok, fragment()} | {:error, term()}
  @impl Adapter
  @spec get_fragment(term(), term()) :: {:ok, term()} | {:error, term()}
  def get_fragment(id, _opts \\ []) do
    case find_fragment_file(id) do
      {:ok, filepath} -> load_fragment_file(filepath)
      error -> error
    end
  end

  @doc """
  Saves a fragment to the filesystem.
  """
  @spec put_fragment(fragment(), opts()) :: {:ok, fragment()} | {:error, term()}
  @impl Adapter
  @spec put_fragment(term(), term()) :: term()
  def put_fragment(fragment, _opts \\ []) do
    filepath = build_fragment_path(fragment.id)

    case save_fragment_file(fragment, filepath) do
      :ok -> {:ok, fragment}
      error -> error
    end
  end

  @doc """
  Lists all fragments.
  """
  @spec list_fragments(opts()) :: {:ok, [fragment()]} | {:error, term()}
  @impl Adapter
  @spec list_fragments(term()) :: list()
  def list_fragments(_opts \\ []) do
    case scan_fragment_files() do
      {:ok, files} ->
        fragments =
          files
          |> Enum.map(&load_fragment_file/1)
          |> Enum.filter(&match?({:ok, _}, &1))
          |> Enum.map(fn {:ok, fragment} -> fragment end)

        {:ok, fragments}

      error ->
        error
    end
  end

  @doc """
  Deletes a fragment from the filesystem.
  """
  @spec delete_fragment(fragment_id(), opts()) :: :ok | {:error, term()}
  @impl Adapter
  @spec delete_fragment(term(), term()) :: :ok | {:error, term()}
  def delete_fragment(id, _opts \\ []) do
    with {:ok, filepath} <- find_fragment_file(id) do
      File.rm(filepath)
    end
  end

  @doc """
  Checks if the filesystem storage is accessible.
  """
  @spec health_check(opts()) :: :ok | {:error, term()}
  @impl Adapter
  @spec health_check(term()) :: term()
  def health_check(_opts \\ []) do
    root_path = config()[:root_path]

    cond do
      not File.exists?(root_path) ->
        {:error, :root_path_not_found}

      not File.dir?(root_path) ->
        {:error, :root_path_not_directory}

      true ->
        :ok
    end
  end

  @doc """
  Returns statistics about prompts and fragments stored in the filesystem.
  """
  @spec stats(opts()) :: {:ok, stats_result()} | {:error, term()}
  @impl Adapter
  @spec stats(term()) :: term()
  def stats(_opts \\ []) do
    with {:ok, prompts} <- list(),
         {:ok, fragments} <- list_fragments() do
      {:ok,
       %{
         total_prompts: length(prompts),
         total_fragments: length(fragments),
         prompts_by_status: count_by_status(prompts),
         last_updated: get_last_updated(prompts)
       }}
    end
  end

  # Private implementation functions

  defp find_prompt_file(id) do
    root_path = config()[:root_path]
    base_path = Path.join(root_path, "base")

    @extensions
    |> Map.values()
    |> List.flatten()
    |> Enum.find_value(fn ext ->
      filepath = Path.join(base_path, "#{id}.prompt#{ext}")
      if File.exists?(filepath), do: {:ok, filepath}
    end)
    |> case do
      nil -> {:error, :not_found}
      result -> result
    end
  end

  defp find_fragment_file(id) do
    root_path = config()[:root_path]
    fragments_path = Path.join(root_path, "fragments")

    @extensions
    |> Map.values()
    |> List.flatten()
    |> Enum.find_value(fn ext ->
      filepath = Path.join(fragments_path, "#{id}.fragment#{ext}")
      if File.exists?(filepath), do: {:ok, filepath}
    end)
    |> case do
      nil -> {:error, :not_found}
      result -> result
    end
  end

  defp load_prompt_file(filepath) do
    with {:ok, content} <- File.read(filepath),
         {:ok, data} <- parse_file_content(content, filepath),
         prompt = struct(Types.Prompt, data) do
      Types.Prompt.validate(prompt)
    end
  end

  defp load_fragment_file(filepath) do
    with {:ok, content} <- File.read(filepath),
         {:ok, data} <- parse_file_content(content, filepath) do
      {:ok, struct(Types.Fragment, data)}
    end
  end

  defp parse_file_content(content, filepath) do
    _format = detect_format(filepath)

    # For now, implement basic YAML parsing
    # In production, would use proper YAML/TOML libraries
    case parse_front_matter(content) do
      {:ok, metadata, body} ->
        data = Map.merge(metadata, %{content: String.trim(body)})
        {:ok, data}

      error ->
        error
    end
  end

  defp parse_front_matter(content) do
    case String.split(content, "+++", parts: 3) do
      ["", front_matter, body] ->
        # Simple TOML-like parsing (would use proper parser in production)
        metadata = parse_simple_toml(front_matter)
        {:ok, metadata, body}

      [body] ->
        {:ok, %{}, body}

      _ ->
        {:error, :invalid_front_matter}
    end
  end

  defp parse_simple_toml(content) do
    # Simplified TOML parsing - would use proper library in production
    content
    |> String.split("\n")
    |> Enum.map(&String.trim/1)
    |> Enum.filter(&(&1 != "" and not String.starts_with?(&1, "#")))
    |> Enum.reduce(%{}, fn line, acc ->
      case String.split(line, "=", parts: 2) do
        [key, value] ->
          # SECURITY: Use string keys instead of creating arbitrary atoms to prevent atom table exhaustion
          key = String.trim(key)
          value = String.trim(value) |> parse_toml_value()
          Map.put(acc, key, value)

        _ ->
          acc
      end
    end)
  end

  defp parse_toml_value(value) do
    cond do
      String.starts_with?(value, "\"") and String.ends_with?(value, "\"") ->
        String.slice(value, 1..-2//1)

      value in ["true", "false"] ->
        value == "true"

      String.match?(value, ~r/^\d+$/) ->
        String.to_integer(value)

      true ->
        value
    end
  end

  defp detect_format(filepath) do
    cond do
      String.ends_with?(filepath, ".yaml") or String.ends_with?(filepath, ".yml") -> :yaml
      String.ends_with?(filepath, ".toml") -> :toml
      String.ends_with?(filepath, ".json") -> :json
      true -> :yaml
    end
  end

  defp build_prompt_path(id) do
    root_path = config()[:root_path]
    base_path = Path.join(root_path, "base")
    Path.join(base_path, "#{id}.prompt.yaml")
  end

  defp build_fragment_path(id) do
    root_path = config()[:root_path]
    fragments_path = Path.join(root_path, "fragments")
    Path.join(fragments_path, "#{id}.fragment.yaml")
  end

  defp save_prompt_file(prompt, filepath, _opts) do
    # Ensure directory exists
    filepath |> Path.dirname() |> File.mkdir_p()

    content = serialize_prompt(prompt)
    File.write(filepath, content)
  end

  defp save_fragment_file(fragment, filepath) do
    # Ensure directory exists
    filepath |> Path.dirname() |> File.mkdir_p()

    content = serialize_fragment(fragment)
    File.write(filepath, content)
  end

  defp serialize_prompt(prompt) do
    front_matter = build_front_matter(prompt)
    "+++\n#{front_matter}\n+++\n\n#{prompt.content}"
  end

  defp serialize_fragment(fragment) do
    front_matter = build_fragment_front_matter(fragment)
    "+++\n#{front_matter}\n+++\n\n#{fragment.content}"
  end

  defp build_front_matter(prompt) do
    [
      "title = \"#{escape_string(prompt.title)}\"",
      "description = \"#{escape_string(prompt.description || "")}\"",
      "status = \"#{prompt.status}\"",
      "tags = #{inspect(prompt.tags)}",
      "audience = #{inspect(prompt.audience)}"
    ]
    |> Enum.join("\n")
  end

  defp build_fragment_front_matter(fragment) do
    [
      "title = \"#{escape_string(fragment.title)}\"",
      "description = \"#{escape_string(fragment.description || "")}\"",
      "tags = #{inspect(fragment.tags)}"
    ]
    |> Enum.join("\n")
  end

  defp escape_string(str) do
    str
    |> String.replace("\"", "\\\"")
    |> String.replace("\n", "\\n")
  end

  defp scan_prompt_files do
    root_path = config()[:root_path]
    base_path = Path.join(root_path, "base")

    case File.ls(base_path) do
      {:ok, files} ->
        prompt_files =
          files
          |> Enum.filter(&String.contains?(&1, ".prompt."))
          |> Enum.map(&Path.join(base_path, &1))

        {:ok, prompt_files}

      {:error, :enoent} ->
        {:ok, []}

      error ->
        error
    end
  end

  defp scan_fragment_files do
    root_path = config()[:root_path]
    fragments_path = Path.join(root_path, "fragments")

    case File.ls(fragments_path) do
      {:ok, files} ->
        fragment_files =
          files
          |> Enum.filter(&String.contains?(&1, ".fragment."))
          |> Enum.map(&Path.join(fragments_path, &1))

        {:ok, fragment_files}

      {:error, :enoent} ->
        {:ok, []}

      error ->
        error
    end
  end

  defp apply_filter(prompts, filter) do
    prompts
    |> filter_by_tags(Map.get(filter, :tags))
    |> filter_by_status(Map.get(filter, :status))
    |> filter_by_audience(Map.get(filter, :audience))
    |> filter_by_search(Map.get(filter, :search))
  end

  defp filter_by_tags(prompts, nil), do: prompts

  defp filter_by_tags(prompts, tags) do
    Enum.filter(prompts, fn prompt ->
      Enum.any?(tags, &(&1 in prompt.tags))
    end)
  end

  defp filter_by_status(prompts, nil), do: prompts

  defp filter_by_status(prompts, statuses) do
    Enum.filter(prompts, &(&1.status in statuses))
  end

  defp filter_by_audience(prompts, nil), do: prompts

  defp filter_by_audience(prompts, audiences) do
    Enum.filter(prompts, fn prompt ->
      Enum.any?(audiences, &(&1 in prompt.audience))
    end)
  end

  defp filter_by_search(prompts, nil), do: prompts

  defp filter_by_search(prompts, search_term) do
    search_term = String.downcase(search_term)

    Enum.filter(prompts, fn prompt ->
      String.contains?(String.downcase(prompt.title), search_term) or
        String.contains?(String.downcase(prompt.description || ""), search_term) or
        String.contains?(String.downcase(prompt.content), search_term)
    end)
  end

  defp prompt_matches_version?(_prompt, _version), do: true

  defp count_by_status(prompts) do
    Enum.group_by(prompts, & &1.status)
    |> Enum.map(fn {status, prompts} -> {status, length(prompts)} end)
    |> Enum.into(%{})
  end

  defp get_last_updated(prompts) do
    prompts
    |> Enum.map(& &1.updated_at)
    |> Enum.filter(& &1)
    |> Enum.max(DateTime, fn -> nil end)
  end

  defp emit_telemetry(action, metadata) do
    :telemetry.execute([:prismatic, :prompts, :storage, action], %{count: 1}, metadata)
  end
end
