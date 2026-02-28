defmodule Prismatic.UWDS.Loader do
  @moduledoc """
  Universal Workflow Definition System (UWDS) Loader.

  Loads and parses UWDS workflows, knowledge chunks, and provider adapters
  for LLM-agnostic workflow execution across multiple AI providers.

  ## Usage

      # Load startup workflow
      {:ok, workflow} = Prismatic.UWDS.Loader.load_workflow("startup-workflow")

      # Load knowledge chunks
      {:ok, chunks} = Prismatic.UWDS.Loader.load_knowledge_chunks(["platform-core-rules", "quality-requirements"])

      # Load provider adapter
      {:ok, adapter} = Prismatic.UWDS.Loader.load_provider_adapter(:claude)

  """

  require Logger

  @uwds_base_path ".aiad/universal"
  @knowledge_chunks_path ".aiad/knowledge-chunks"
  @providers_path ".aiad/providers"
  @sync_path ".aiad/sync"

  # ============================================================================
  # Public API
  # ============================================================================

  @doc """
  Loads a UWDS workflow by ID.

  ## Examples

      iex> Prismatic.UWDS.Loader.load_workflow("startup-workflow")
      {:ok, %{workflow: %{id: "session-startup", ...}, phases: [...]}}

  """
  @spec load_workflow(String.t()) :: {:ok, map()} | {:error, term()}
  def load_workflow(workflow_id) do
    path = Path.join([@uwds_base_path, "workflows", "#{workflow_id}.uwds.yaml"])

    with {:ok, content} <- read_yaml_file(path),
         {:ok, parsed} <- parse_workflow(content) do
      Logger.debug("Loaded UWDS workflow: #{workflow_id}")
      {:ok, parsed}
    else
      {:error, reason} ->
        Logger.warning("Failed to load workflow #{workflow_id}: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @doc """
  Loads multiple knowledge chunks by their IDs.

  ## Examples

      iex> Prismatic.UWDS.Loader.load_knowledge_chunks(["platform-core-rules"])
      {:ok, [%{chunk_id: "platform-core-rules", content: %{...}}]}

  """
  @spec load_knowledge_chunks([String.t()]) :: {:ok, [map()]} | {:error, term()}
  def load_knowledge_chunks(chunk_ids) when is_list(chunk_ids) do
    results =
      chunk_ids
      |> Enum.map(&load_knowledge_chunk/1)
      |> Enum.reduce({:ok, []}, fn
        {:ok, chunk}, {:ok, acc} -> {:ok, [chunk | acc]}
        {:error, reason}, _ -> {:error, reason}
        _, {:error, reason} -> {:error, reason}
      end)

    case results do
      {:ok, chunks} -> {:ok, Enum.reverse(chunks)}
      error -> error
    end
  end

  @doc """
  Loads a single knowledge chunk by ID.
  """
  @spec load_knowledge_chunk(String.t()) :: {:ok, map()} | {:error, term()}
  def load_knowledge_chunk(chunk_id) do
    path = Path.join([@knowledge_chunks_path, "#{chunk_id}.chunk.yaml"])

    with {:ok, content} <- read_yaml_file(path),
         {:ok, parsed} <- parse_knowledge_chunk(content) do
      Logger.debug("Loaded knowledge chunk: #{chunk_id}")
      {:ok, parsed}
    else
      {:error, reason} ->
        Logger.warning("Failed to load chunk #{chunk_id}: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @doc """
  Loads a provider adapter configuration.

  ## Examples

      iex> Prismatic.UWDS.Loader.load_provider_adapter(:claude)
      {:ok, %{provider: %{id: "claude", ...}, tool_mapping: %{...}}}

  """
  @spec load_provider_adapter(atom()) :: {:ok, map()} | {:error, term()}
  def load_provider_adapter(provider) when provider in [:claude, :gemini, :zed] do
    path = Path.join([@providers_path, Atom.to_string(provider), "adapter.yaml"])

    with {:ok, content} <- read_yaml_file(path),
         {:ok, parsed} <- parse_provider_adapter(content) do
      Logger.debug("Loaded provider adapter: #{provider}")
      {:ok, parsed}
    else
      {:error, reason} ->
        Logger.warning("Failed to load adapter #{provider}: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @doc """
  Loads the current session state from sync.
  """
  @spec load_session_state() :: {:ok, map()} | {:error, term()}
  def load_session_state do
    path = Path.join([@sync_path, "current-session.yaml"])

    with {:ok, content} <- read_yaml_file(path),
         {:ok, parsed} <- parse_session_state(content) do
      Logger.debug("Loaded session state")
      {:ok, parsed}
    else
      {:error, reason} ->
        Logger.warning("Failed to load session state: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @doc """
  Saves session state to sync file.
  """
  @spec save_session_state(map()) :: :ok | {:error, term()}
  def save_session_state(state) when is_map(state) do
    path = Path.join([@sync_path, "current-session.yaml"])

    yaml_content = encode_yaml(state)

    case File.write(path, yaml_content) do
      :ok ->
        Logger.debug("Saved session state")
        :ok

      {:error, reason} ->
        Logger.warning("Failed to save session state: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @doc """
  Lists all available workflows.
  """
  @spec list_workflows() :: {:ok, [String.t()]} | {:error, term()}
  def list_workflows do
    path = Path.join([@uwds_base_path, "workflows"])

    case File.ls(path) do
      {:ok, files} ->
        workflows =
          files
          |> Enum.filter(&String.ends_with?(&1, ".uwds.yaml"))
          |> Enum.map(&String.replace(&1, ".uwds.yaml", ""))

        {:ok, workflows}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Lists all available knowledge chunks.
  """
  @spec list_knowledge_chunks() :: {:ok, [String.t()]} | {:error, term()}
  def list_knowledge_chunks do
    case File.ls(@knowledge_chunks_path) do
      {:ok, files} ->
        chunks =
          files
          |> Enum.filter(&String.ends_with?(&1, ".chunk.yaml"))
          |> Enum.map(&String.replace(&1, ".chunk.yaml", ""))

        {:ok, chunks}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Lists all available providers.
  """
  # Memory Safety: Whitelist of valid UWDS providers to prevent atom table exhaustion
  @valid_uwds_providers ~w(claude gemini zed anthropic openai ollama)a

  @spec list_providers() :: {:ok, [atom()]} | {:error, term()}
  def list_providers do
    case File.ls(@providers_path) do
      {:ok, dirs} ->
        providers =
          dirs
          |> Enum.filter(&File.dir?(Path.join(@providers_path, &1)))
          |> Enum.map(&safe_provider_atom/1)
          |> Enum.reject(&is_nil/1)

        {:ok, providers}

      {:error, reason} ->
        {:error, reason}
    end
  end

  # Memory Safety: Convert provider string to atom using whitelist
  defp safe_provider_atom(provider_name) when is_binary(provider_name) do
    case Enum.find(@valid_uwds_providers, fn atom -> Atom.to_string(atom) == provider_name end) do
      nil ->
        # Unknown provider - try to_existing_atom first for safety
        try do
          String.to_existing_atom(provider_name)
        rescue
          ArgumentError -> nil
        end

      atom ->
        atom
    end
  end

  @doc """
  Loads mandatory knowledge chunks based on workflow requirements.
  """
  @spec load_mandatory_chunks(map()) :: {:ok, [map()]} | {:error, term()}
  def load_mandatory_chunks(%{knowledge_requirements: %{mandatory: mandatory}}) do
    chunk_ids = Enum.map(mandatory, & &1["chunk_id"])
    load_knowledge_chunks(chunk_ids)
  end

  def load_mandatory_chunks(_), do: {:ok, []}

  @doc """
  Validates a UWDS workflow against the schema.
  """
  @spec validate_workflow(map()) :: :ok | {:error, [String.t()]}
  def validate_workflow(workflow) do
    errors = []

    errors =
      if Map.has_key?(workflow, "uwds_version"),
        do: errors,
        else: ["Missing uwds_version" | errors]

    errors =
      if Map.has_key?(workflow, "workflow"),
        do: errors,
        else: ["Missing workflow" | errors]

    errors =
      if Map.has_key?(workflow, "phases"),
        do: errors,
        else: ["Missing phases" | errors]

    if errors == [], do: :ok, else: {:error, Enum.reverse(errors)}
  end

  # ============================================================================
  # Private Functions
  # ============================================================================

  defp read_yaml_file(path) do
    case File.read(path) do
      {:ok, content} -> {:ok, content}
      {:error, :enoent} -> {:error, {:file_not_found, path}}
      {:error, reason} -> {:error, reason}
    end
  end

  defp parse_workflow(yaml_content) do
    case YamlElixir.read_from_string(yaml_content) do
      {:ok, parsed} ->
        case validate_workflow(parsed) do
          :ok -> {:ok, atomize_keys(parsed)}
          error -> error
        end

      {:error, reason} ->
        {:error, {:yaml_parse_error, reason}}
    end
  end

  defp parse_knowledge_chunk(yaml_content) do
    case YamlElixir.read_from_string(yaml_content) do
      {:ok, parsed} -> {:ok, atomize_keys(parsed)}
      {:error, reason} -> {:error, {:yaml_parse_error, reason}}
    end
  end

  defp parse_provider_adapter(yaml_content) do
    case YamlElixir.read_from_string(yaml_content) do
      {:ok, parsed} -> {:ok, atomize_keys(parsed)}
      {:error, reason} -> {:error, {:yaml_parse_error, reason}}
    end
  end

  defp parse_session_state(yaml_content) do
    case YamlElixir.read_from_string(yaml_content) do
      {:ok, parsed} -> {:ok, atomize_keys(parsed)}
      {:error, reason} -> {:error, {:yaml_parse_error, reason}}
    end
  end

  defp encode_yaml(data) do
    # Simple YAML encoding for maps
    data
    |> stringify_keys()
    |> encode_yaml_value(0)
  end

  defp encode_yaml_value(map, indent) when is_map(map) do
    map
    |> Enum.map(fn {k, v} ->
      key_str = String.duplicate("  ", indent) <> "#{k}:"

      case v do
        v when is_map(v) ->
          key_str <> "\n" <> encode_yaml_value(v, indent + 1)

        v when is_list(v) ->
          key_str <> "\n" <> encode_yaml_list(v, indent + 1)

        v ->
          key_str <> " " <> encode_yaml_scalar(v)
      end
    end)
    |> Enum.join("\n")
  end

  defp encode_yaml_list(list, indent) do
    list
    |> Enum.map(fn item ->
      prefix = String.duplicate("  ", indent) <> "- "

      case item do
        item when is_map(item) ->
          # First key-value on same line as dash
          [{first_k, first_v} | rest] = Map.to_list(item)

          first_line = prefix <> "#{first_k}: " <> encode_yaml_scalar(first_v)

          rest_lines =
            rest
            |> Enum.map(fn {k, v} ->
              String.duplicate("  ", indent + 1) <> "#{k}: " <> encode_yaml_scalar(v)
            end)
            |> Enum.join("\n")

          if rest_lines == "", do: first_line, else: first_line <> "\n" <> rest_lines

        item ->
          prefix <> encode_yaml_scalar(item)
      end
    end)
    |> Enum.join("\n")
  end

  defp encode_yaml_scalar(nil), do: "null"
  defp encode_yaml_scalar(true), do: "true"
  defp encode_yaml_scalar(false), do: "false"
  defp encode_yaml_scalar(v) when is_integer(v), do: Integer.to_string(v)
  defp encode_yaml_scalar(v) when is_float(v), do: Float.to_string(v)
  defp encode_yaml_scalar(v) when is_atom(v), do: Atom.to_string(v)

  defp encode_yaml_scalar(v) when is_binary(v) do
    if String.contains?(v, "\n") do
      "|\n" <> (v |> String.split("\n") |> Enum.map(&("  " <> &1)) |> Enum.join("\n"))
    else
      "\"#{v}\""
    end
  end

  defp atomize_keys(map) when is_map(map) do
    # Keep string keys to prevent atom memory leaks
    Map.new(map, fn
      {k, v} -> {k, atomize_keys(v)}
    end)
  end

  defp atomize_keys(list) when is_list(list) do
    Enum.map(list, &atomize_keys/1)
  end

  defp atomize_keys(value), do: value

  defp stringify_keys(map) when is_map(map) do
    Map.new(map, fn
      {k, v} when is_atom(k) -> {Atom.to_string(k), stringify_keys(v)}
      {k, v} -> {k, stringify_keys(v)}
    end)
  end

  defp stringify_keys(list) when is_list(list) do
    Enum.map(list, &stringify_keys/1)
  end

  defp stringify_keys(value), do: value
end
