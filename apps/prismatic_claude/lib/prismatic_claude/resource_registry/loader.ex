defmodule PrismaticClaude.ResourceRegistry.Loader do
  @moduledoc """
  File system loader for AIAD and Claude resources.

  Scans directory structures, identifies resource types based on file patterns and locations,
  and creates structured resource entries with parsed metadata.
  """

  alias PrismaticClaude.ResourceRegistry.Parser

  require Logger

  @type scan_result :: %{
          agents: [map()],
          commands: [map()],
          policies: [map()],
          workflows: [map()],
          sessions: [map()],
          metadata: [map()],
          total_loaded: non_neg_integer(),
          total_errors: non_neg_integer(),
          errors: [map()]
        }

  @doc """
  Scan a directory and load all resources found within.

  ## Examples

      iex> Loader.scan_directory(".aiad", :aiad)
      {:ok, %{agents: [...], commands: [...], total_loaded: 745}}

      iex> Loader.scan_directory(".claude", :claude)
      {:ok, %{sessions: [...], metadata: [...], total_loaded: 89}}
  """
  @spec scan_directory(String.t(), :aiad | :claude) :: {:ok, scan_result()} | {:error, term()}
  def scan_directory(dir_path, source) do
    scan_result = %{
      agents: [],
      commands: [],
      policies: [],
      workflows: [],
      sessions: [],
      metadata: [],
      total_loaded: 0,
      total_errors: 0,
      errors: []
    }

    if File.exists?(dir_path) do
      result = scan_directory_recursive(dir_path, source, scan_result)
      {:ok, result}
    else
      Logger.warning("Directory does not exist: #{dir_path}")
      {:ok, scan_result}
    end
  rescue
    error ->
      Logger.error("Failed to scan directory #{dir_path}: #{inspect(error)}")
      {:error, {:scan_failed, error}}
  end

  @doc """
  Classify a single file into a resource type without reading its content.

  Returns the resource type atom or `nil` when the file is not a recognized resource.
  Shared with the incremental reconciler so classification stays in one place.

  ## Examples

      iex> alias PrismaticClaude.ResourceRegistry.Loader
      iex> Loader.resource_type(".aiad/agents/archer-supreme.md", :aiad)
      :agent

      iex> alias PrismaticClaude.ResourceRegistry.Loader
      iex> Loader.resource_type("README.md", :aiad)
      nil
  """
  @spec resource_type(String.t(), :aiad | :claude) ::
          :agent | :command | :policy | :workflow | :session | :metadata | nil
  def resource_type(file_path, source), do: determine_resource_type(file_path, source)

  @doc """
  Load and parse a single resource file into the canonical resource-entry map.

  This is the single source of truth for entry shape and id generation; the incremental
  reconciler calls it so warm-boot entries are byte-for-byte identical to full-scan entries.

  Returns `{:ok, entry}` where `entry` is the canonical resource-entry map, or
  `{:error, reason}` when the file cannot be read or stat-ed.
  """
  @spec load_file(String.t(), atom(), :aiad | :claude) :: {:ok, map()} | {:error, term()}
  def load_file(file_path, type, source), do: load_resource_file(file_path, type, source)

  @doc """
  Deterministic resource id for a path (matches the id stored during scanning).

  ## Examples

      iex> alias PrismaticClaude.ResourceRegistry.Loader
      iex> Loader.resource_id(".aiad/agents/archer-supreme.md")
      "archer-supreme"
  """
  @spec resource_id(String.t()) :: String.t()
  def resource_id(file_path), do: generate_resource_id(file_path, :metadata)

  ## Private Functions

  defp scan_directory_recursive(dir_path, source, acc) do
    case File.ls(dir_path) do
      {:ok, entries} ->
        Enum.reduce(entries, acc, fn entry, acc_inner ->
          full_path = Path.join(dir_path, entry)
          process_entry(full_path, source, acc_inner)
        end)

      {:error, reason} ->
        error = %{path: dir_path, reason: reason, type: :directory_read_error}
        %{acc | errors: [error | acc.errors], total_errors: acc.total_errors + 1}
    end
  end

  defp process_entry(path, source, acc) do
    cond do
      File.dir?(path) ->
        # Recursively scan subdirectories
        scan_directory_recursive(path, source, acc)

      File.regular?(path) ->
        # Process individual files
        process_file(path, source, acc)

      true ->
        # Skip special files (symlinks, devices, etc.)
        acc
    end
  end

  defp process_file(file_path, source, acc) do
    resource_type = determine_resource_type(file_path, source)

    case resource_type do
      nil ->
        # Not a resource file, skip silently
        acc

      type ->
        case load_resource_file(file_path, type, source) do
          {:ok, resource} ->
            add_resource_to_acc(acc, type, resource)

          {:error, reason} ->
            error = %{path: file_path, reason: reason, type: :file_load_error}
            %{acc | errors: [error | acc.errors], total_errors: acc.total_errors + 1}
        end
    end
  end

  defp determine_resource_type(file_path, source) do
    basename = Path.basename(file_path)
    dirname = Path.dirname(file_path)
    extension = Path.extname(file_path)

    cond do
      # AIAD resources
      source == :aiad and String.contains?(dirname, "/agents") and extension == ".md" ->
        :agent

      source == :aiad and String.contains?(dirname, "/commands") and extension == ".md" ->
        :command

      source == :aiad and String.contains?(dirname, "/policies") and extension == ".md" ->
        :policy

      source == :aiad and String.contains?(dirname, "/workflows") and extension in [".md", ".yaml", ".yml"] ->
        :workflow

      # Claude resources
      source == :claude and String.contains?(dirname, "/session-context") and extension == ".md" ->
        :session

      # General metadata files
      extension in [".json", ".yaml", ".yml"] and not String.contains?(basename, "package") ->
        :metadata

      true ->
        nil
    end
  end

  defp load_resource_file(file_path, type, source) do
    case File.read(file_path) do
      {:ok, content} ->
        case File.stat(file_path) do
          {:ok, stat} ->
            resource = create_resource_entry(file_path, content, type, source, stat.mtime)
            {:ok, resource}

          {:error, reason} ->
            {:error, {:stat_failed, reason}}
        end

      {:error, reason} ->
        {:error, {:read_failed, reason}}
    end
  rescue
    error ->
      {:error, {:load_failed, error}}
  end

  defp create_resource_entry(file_path, content, type, source, mtime) do
    id = generate_resource_id(file_path, type)
    name = extract_resource_name(file_path, type)
    parsed_metadata = Parser.parse_metadata(content, type, file_path)
    content_hash = :crypto.hash(:sha256, content) |> Base.encode16(case: :lower)

    # Convert Erlang datetime to DateTime
    file_modified_at =
      case mtime do
        {{year, month, day}, {hour, minute, second}} ->
          {:ok, datetime} = DateTime.new(Date.new!(year, month, day), Time.new!(hour, minute, second))
          datetime

        _ ->
          DateTime.utc_now()
      end

    %{
      id: id,
      type: type,
      name: name,
      path: file_path,
      source: source,
      content: content,
      metadata: %{
        file_size: byte_size(content),
        line_count: count_lines(content),
        extension: Path.extname(file_path)
      },
      parsed_metadata: parsed_metadata,
      hash: content_hash,
      loaded_at: DateTime.utc_now(),
      file_modified_at: file_modified_at
    }
  end

  defp generate_resource_id(file_path, type) do
    basename = Path.basename(file_path, Path.extname(file_path))

    # Clean up the basename to create a valid ID
    basename
    |> String.replace(~r/[^a-zA-Z0-9_-]/, "-")
    |> String.replace(~r/-+/, "-")
    |> String.trim("-")
    |> case do
      "" -> "#{type}-#{:crypto.strong_rand_bytes(4) |> Base.encode16(case: :lower)}"
      cleaned -> cleaned
    end
  end

  defp extract_resource_name(file_path, type) do
    basename = Path.basename(file_path, Path.extname(file_path))

    # Convert filename to human-readable name
    basename
    |> String.replace("-", " ")
    |> String.replace("_", " ")
    |> String.split()
    |> Enum.map_join(" ", &String.capitalize/1)
    |> case do
      "" -> String.capitalize(to_string(type))
      name -> name
    end
  end

  defp add_resource_to_acc(acc, type, resource) do
    case type do
      :agent ->
        %{acc | agents: [resource | acc.agents], total_loaded: acc.total_loaded + 1}

      :command ->
        %{acc | commands: [resource | acc.commands], total_loaded: acc.total_loaded + 1}

      :policy ->
        %{acc | policies: [resource | acc.policies], total_loaded: acc.total_loaded + 1}

      :workflow ->
        %{acc | workflows: [resource | acc.workflows], total_loaded: acc.total_loaded + 1}

      :session ->
        %{acc | sessions: [resource | acc.sessions], total_loaded: acc.total_loaded + 1}

      :metadata ->
        %{acc | metadata: [resource | acc.metadata], total_loaded: acc.total_loaded + 1}
    end
  end

  defp count_lines(content) when is_binary(content) do
    content
    |> String.split("\n")
    |> length()
  end
end
