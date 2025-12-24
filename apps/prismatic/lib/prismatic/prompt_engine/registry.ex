defmodule Prismatic.PromptEngine.Registry do
  @moduledoc """
  Prompt registry that loads and indexes prompts from `.claude/prompts/`.

  Provides filesystem-based prompt discovery with automatic reloading,
  metadata parsing from markdown frontmatter, and efficient lookup.

  ## Features

  - Automatic prompt discovery from `.claude/prompts/**/*.md`
  - Frontmatter parsing for metadata (category, description, params)
  - In-memory indexing for fast lookup
  - Hot-reload support during development
  - Category and tag-based organization

  ## Architecture

  The registry uses a GenServer to maintain an in-memory index of all
  available prompts. Prompts are loaded from markdown files with optional
  frontmatter for metadata.

  ## Prompt File Format

  ```markdown
  ---
  category: osint
  description: Advanced OSINT investigation workflow
  required_params:
    - target
    - depth
  optional_params:
    - include_social
    - max_results
  tags:
    - intelligence
    - investigation
  ---

  # OSINT Investigation

  Investigate {{target}} with depth level {{depth}}.
  {{#include_social}}Include social media analysis.{{/include_social}}
  ```

  ## Examples

      # Get prompt content
      {:ok, content} = Registry.get("osint-intelligence-development")

      # List all prompts
      {:ok, prompts} = Registry.list_all()

      # Get metadata only
      {:ok, metadata} = Registry.get_metadata("storage-adapter-development")

      # Reload from filesystem
      :ok = Registry.reload()
  """

  use GenServer
  require Logger

  @prompts_dir ".claude/prompts"
  @registry_table :prompt_registry

  # Client API

  @doc """
  Start the registry GenServer.
  """
  @spec start_link(term()) :: {:ok, pid()} | {:error, term()}
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Get prompt content by name.

  Returns the raw markdown content with frontmatter stripped.

  ## Examples

      {:ok, content} = Registry.get("osint-intelligence-development")
      # => "Investigate {{target}} with depth level {{depth}}..."

      Registry.get("nonexistent")
      # => {:error, {:prompt_not_found, "nonexistent"}}
  """
  @spec get(String.t()) :: {:ok, String.t()} | {:error, {:prompt_not_found, String.t()}}
  def get(name) do
    case :ets.lookup(@registry_table, name) do
      [{^name, prompt_data}] -> {:ok, prompt_data.content}
      [] -> {:error, {:prompt_not_found, name}}
    end
  end

  @doc """
  Get prompt metadata without content.

  Returns frontmatter metadata and file information.

  ## Examples

      {:ok, metadata} = Registry.get_metadata("osint-intelligence-development")
      # => %{
      #   name: "osint-intelligence-development",
      #   category: "osint",
      #   description: "...",
      #   required_params: ["target", "depth"],
      #   optional_params: ["include_social"],
      #   tags: ["intelligence", "investigation"],
      #   file_path: ".claude/prompts/osint-intelligence-development.md"
      # }
  """
  @spec get_metadata(String.t()) :: {:ok, map()} | {:error, {:prompt_not_found, String.t()}}
  def get_metadata(name) do
    case :ets.lookup(@registry_table, name) do
      [{^name, prompt_data}] ->
        metadata = Map.drop(prompt_data, [:content])
        {:ok, metadata}

      [] ->
        {:error, {:prompt_not_found, name}}
    end
  end

  @doc """
  List all available prompts with metadata.

  ## Examples

      {:ok, prompts} = Registry.list_all()
      # => [
      #   %{name: "osint-intelligence-development", category: "osint", ...},
      #   %{name: "storage-adapter-development", category: "development", ...}
      # ]
  """
  @spec list_all() :: {:ok, [map()]}
  def list_all do
    prompts =
      @registry_table
      |> :ets.tab2list()
      |> Enum.map(fn {_name, prompt_data} ->
        Map.drop(prompt_data, [:content])
      end)
      |> Enum.sort_by(& &1.name)

    {:ok, prompts}
  end

  @doc """
  Reload all prompts from filesystem.

  Useful during development when prompts are updated.

  ## Examples

      :ok = Registry.reload()
  """
  @spec reload() :: :ok
  def reload do
    GenServer.call(__MODULE__, :reload, 30_000)
  end

  # Server Callbacks

  @impl true
  def init(_opts) do
    # Create ETS table for prompt registry
    :ets.new(@registry_table, [
      :set,
      :named_table,
      :public,
      read_concurrency: true
    ])

    # Initial load
    {:ok, count} = load_prompts()
    Logger.info("Loaded #{count} prompts from #{@prompts_dir}")

    {:ok,
     %{prompts_dir: @prompts_dir, loaded_at: DateTime.utc_now() |> DateTime.truncate(:second)}}
  end

  @impl true
  def handle_call(:reload, _from, state) do
    {:ok, count} = load_prompts()
    Logger.info("Reloaded #{count} prompts from #{@prompts_dir}")
    new_state = %{state | loaded_at: DateTime.utc_now() |> DateTime.truncate(:second)}
    {:reply, :ok, new_state}
  end

  # Private Functions

  defp load_prompts do
    case File.exists?(@prompts_dir) do
      true ->
        # Use GitTrees for O(1) indexed lookup instead of O(n) filesystem traversal
        {:ok, all_files} = PrismaticCore.GitTrees.list_files(@prompts_dir, extension: ".md")

        prompt_files = Enum.reject(all_files, &String.contains?(&1, "README"))

        # Clear existing entries
        :ets.delete_all_objects(@registry_table)

        # Load each prompt file
        loaded =
          prompt_files
          |> Enum.map(&load_prompt_file/1)
          |> Enum.filter(&match?({:ok, _}, &1))

        {:ok, length(loaded)}

      false ->
        Logger.warning("Prompts directory not found: #{@prompts_dir}")
        {:ok, 0}
    end
  end

  defp load_prompt_file(file_path) do
    with {:ok, raw_content} <- File.read(file_path),
         {:ok, prompt_data} <- parse_prompt(raw_content, file_path) do
      # Extract name from filename
      name = extract_prompt_name(file_path)

      # Store in ETS
      entry = Map.put(prompt_data, :name, name)
      :ets.insert(@registry_table, {name, entry})

      {:ok, name}
    else
      error ->
        Logger.warning("Failed to load prompt #{file_path}: #{inspect(error)}")
        error
    end
  end

  defp extract_prompt_name(file_path) do
    file_path
    |> Path.basename(".md")
    |> String.downcase()
  end

  defp parse_prompt(raw_content, file_path) do
    case extract_frontmatter(raw_content) do
      {:ok, frontmatter, content} ->
        {:ok,
         %{
           content: String.trim(content),
           category: frontmatter["category"],
           description: frontmatter["description"],
           required_params: frontmatter["required_params"] || [],
           optional_params: frontmatter["optional_params"] || [],
           tags: frontmatter["tags"] || [],
           file_path: file_path,
           loaded_at: DateTime.utc_now() |> DateTime.truncate(:second)
         }}

      {:error, _} ->
        # No frontmatter, just content
        {:ok,
         %{
           content: String.trim(raw_content),
           category: infer_category(file_path),
           description: nil,
           required_params: [],
           optional_params: [],
           tags: [],
           file_path: file_path,
           loaded_at: DateTime.utc_now() |> DateTime.truncate(:second)
         }}
    end
  end

  defp extract_frontmatter(content) do
    case Regex.run(~r/\A---\n(.+?)\n---\n(.+)\z/s, content) do
      [_, frontmatter_yaml, body] ->
        case parse_yaml(frontmatter_yaml) do
          {:ok, frontmatter} -> {:ok, frontmatter, body}
          error -> error
        end

      nil ->
        {:error, :no_frontmatter}
    end
  end

  defp parse_yaml(yaml_string) do
    # Simple YAML parser for frontmatter
    # Supports basic key: value and key: [list] formats
    lines =
      yaml_string
      |> String.split("\n")
      |> Enum.reject(&(&1 == "" || String.starts_with?(&1, "#")))

    parsed =
      Enum.reduce(lines, {:ok, %{}, nil}, fn line, acc ->
        case acc do
          {:ok, map, nil} ->
            # Top-level key
            case String.split(line, ":", parts: 2) do
              [key, value] ->
                key = String.trim(key)
                value = String.trim(value)

                cond do
                  value == "" || value == "[]" ->
                    # Array or object follows
                    {:ok, map, key}

                  String.starts_with?(value, "[") && String.ends_with?(value, "]") ->
                    # Inline array
                    items =
                      value
                      |> String.slice(1..-2//1)
                      |> String.split(",")
                      |> Enum.map(&String.trim/1)

                    {:ok, Map.put(map, key, items), nil}

                  true ->
                    # Simple value
                    {:ok, Map.put(map, key, value), nil}
                end

              _ ->
                acc
            end

          {:ok, map, current_key} ->
            # Array item for current key
            if String.starts_with?(line, "  - ") || String.starts_with?(line, "    - ") do
              item = line |> String.replace(~r/^\s*-\s*/, "") |> String.trim()
              existing = Map.get(map, current_key, [])
              {:ok, Map.put(map, current_key, existing ++ [item]), current_key}
            else
              # New top-level key
              case String.split(line, ":", parts: 2) do
                [key, value] ->
                  key = String.trim(key)
                  value = String.trim(value)
                  {:ok, Map.put(map, key, value), nil}

                _ ->
                  acc
              end
            end

          error ->
            error
        end
      end)

    case parsed do
      {:ok, map, _} -> {:ok, map}
      error -> error
    end
  end

  defp infer_category(file_path) do
    # Infer category from directory structure
    cond do
      String.contains?(file_path, "/osint/") -> "osint"
      String.contains?(file_path, "/development/") -> "development"
      String.contains?(file_path, "/analysis/") -> "analysis"
      String.contains?(file_path, "/storage/") -> "storage"
      true -> "general"
    end
  end
end
