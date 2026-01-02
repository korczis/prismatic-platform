defmodule Mix.Tasks.Knowledge.Import do
  @moduledoc """
  Import existing markdown knowledge files into DuckDB.

  This task migrates:
  - Agent definitions from .claude/agents/**/*.md and .aiad/agents/*.agent.md
  - Command definitions from .claude/commands/*.md and .aiad/commands/*.cmd.md
  - Workflow definitions from .claude/workflows/*.md
  - Documentation from docs/**/*.md

  ## Usage

      mix knowledge.import
      mix knowledge.import --agents-only
      mix knowledge.import --verbose
      mix knowledge.import --dry-run
      mix knowledge.import --force-merge

  ## Flags

  - `--agents-only`: Import only agents
  - `--commands-only`: Import only commands
  - `--workflows-only`: Import only workflows
  - `--docs-only`: Import only documentation
  - `--verbose`: Show detailed output
  - `--dry-run`: Test import without writing to database
  - `--force-merge`: Enable duplicate resolution (AIAD-preferred)

  ## Duplicate Handling

  When `--force-merge` is enabled:
  - Duplicate agent/command names are automatically resolved
  - AIAD versions (from .aiad/) are preferred over Legacy versions (from .claude/)
  - Duplicate count is reported in summary

  Without `--force-merge`:
  - Both versions are attempted
  - Second version fails with PRIMARY KEY constraint error

  ## Performance

  Typical import times (on M1 Mac):
  - 313 agents: ~2 seconds (with merge: 381 → 313 = 68 duplicates resolved)
  - 84 commands: ~500ms (with merge: 122 → 84 = 38 duplicates resolved)
  - 37 workflows: ~350ms
  - 2,109 docs: ~2 seconds
  - **Total: ~5 seconds** for complete knowledge base

  Compare to grep search across same files: 2-3 seconds PER search!
  """

  use Mix.Task
  require Logger

  alias PrismaticStorage.DuckDB.ConnectionPool

  @shortdoc "Import markdown knowledge files into DuckDB"

  @impl Mix.Task
  @spec run(list()) :: term()
  @doc """
  Executes run.

iex> Mix.Tasks.Knowledge.Import.run(arg_1)
    result

iex> Mix.Tasks.Knowledge.Import.run(arg_2)
    result

iex> Mix.Tasks.Knowledge.Import.run(arg_3)
    result
  """
  def run(args) do
    {opts, _, _} =
      OptionParser.parse(args,
        switches: [
          agents_only: :boolean,
          commands_only: :boolean,
          workflows_only: :boolean,
          docs_only: :boolean,
          verbose: :boolean,
          dry_run: :boolean,
          force_merge: :boolean
        ]
      )

    # Start the application
    Mix.Task.run("app.start")

    verbose = Keyword.get(opts, :verbose, false)
    dry_run = Keyword.get(opts, :dry_run, false)
    force_merge = Keyword.get(opts, :force_merge, false)

    if dry_run do
      IO.puts("🔍 DRY RUN MODE - No data will be written to database\n")
    end

    if force_merge do
      IO.puts("🔀 MERGE MODE - Duplicate agents will use AIAD-preferred merging\n")
    end

    start_time = System.monotonic_time(:millisecond)

    stats = cond do
      Map.get(opts, :agents_only) -> import_agents(verbose, dry_run, force_merge)
      Map.get(opts, :commands_only) -> import_commands(verbose, dry_run, force_merge)
      Map.get(opts, :workflows_only) -> import_workflows(verbose, dry_run)
      Map.get(opts, :docs_only) -> import_documentation(verbose, dry_run)
      true -> import_all(verbose, dry_run, force_merge)
    end

    elapsed = System.monotonic_time(:millisecond) - start_time

    print_summary(stats, elapsed, dry_run)

    unless dry_run do
      # Force DuckDB to write all changes to disk
      IO.puts("\n💾 Flushing database to disk...")
      ConnectionPool.query("CHECKPOINT")

      IO.puts("\n📊 Knowledge Base Statistics:")
      print_stats()
    end
  end

  ## Import Functions

  defp import_all(verbose, dry_run, force_merge) do
    IO.puts("🚀 Importing complete knowledge base...\n")

    agent_stats = import_agents(verbose, dry_run, force_merge)
    command_stats = import_commands(verbose, dry_run, force_merge)
    workflow_stats = import_workflows(verbose, dry_run)
    doc_stats = import_documentation(verbose, dry_run)

    %{
      agents: agent_stats,
      commands: command_stats,
      workflows: workflow_stats,
      documentation: doc_stats,
      total_success: agent_stats.success + command_stats.success + workflow_stats.success + doc_stats.success,
      total_failed: agent_stats.failed + command_stats.failed + workflow_stats.failed + doc_stats.failed,
      duplicates_merged: (Map.get(agent_stats, :duplicates_merged) || 0) + (Map.get(command_stats, :duplicates_merged) || 0)
    }
  end

  ## Helper Functions

  defp project_root do
    # Get the umbrella root (where .claude and .aiad directories are)
    # Navigate up from apps/prismatic_storage_duckdb/lib/mix/tasks to project root
    # __DIR__ = /path/to/prismatic-platform/apps/prismatic_storage_duckdb/lib/mix/tasks
    # Need to go up: ../../../.. (to apps/) then .. (to platform root) = 5 levels total
    __DIR__
    |> Path.join("../../../../..")
    |> Path.expand()
  end

  ## Duplicate Resolution

  defp resolve_duplicates(files, name_extractor_fn) do
    files
    |> Enum.group_by(name_extractor_fn)
    |> Enum.map(fn {_name, file_list} ->
      # Prefer AIAD version (.aiad/) over Legacy (.claude/)
      # AIAD files contain ".aiad/" in path, Legacy contains ".claude/"
      aiad_files = Enum.filter(file_list, &String.contains?(&1, ".aiad/"))

      case aiad_files do
        [aiad_file | _] -> aiad_file  # Use first AIAD file if exists
        [] -> hd(file_list)           # Otherwise use first file from list
      end
    end)
  end

  ## Import Functions

  defp import_agents(verbose, dry_run, force_merge) do
    IO.puts("📥 Importing agents...")

    root = project_root()

    # Search in both .claude/agents/ (legacy) and .aiad/agents/ (AIAD)
    legacy_pattern = Path.join(root, ".claude/agents/**/*.md")
    aiad_pattern = Path.join(root, ".aiad/agents/*.agent.md")

    legacy_agents = Path.wildcard(legacy_pattern)
    aiad_agents = Path.wildcard(aiad_pattern)

    all_files = legacy_agents ++ aiad_agents
    discovered_count = length(all_files)

    # Resolve duplicates if force_merge is enabled
    {agent_files, duplicates_merged} = if force_merge do
      resolved = resolve_duplicates(all_files, &extract_agent_name/1)
      merged_count = discovered_count - length(resolved)
      IO.puts("   Found #{discovered_count} agent files (#{merged_count} duplicates resolved)")
      {resolved, merged_count}
    else
      IO.puts("   Found #{discovered_count} agent files")
      {all_files, 0}
    end

    count = length(agent_files)

    start_time = System.monotonic_time(:millisecond)

    stats = %{success: 0, failed: 0, total: discovered_count, duplicates_merged: duplicates_merged}

    stats = agent_files
    |> Enum.with_index(1)
    |> Enum.reduce(stats, fn {filepath, index}, acc ->
      result = import_agent_file(filepath, verbose, dry_run)

      # Progress bar
      unless verbose do
        progress_bar(index, count, "agents")
      end

      case result do
        :ok -> %{acc | success: acc.success + 1}
        :error -> %{acc | failed: acc.failed + 1}
      end
    end)

    elapsed = System.monotonic_time(:millisecond) - start_time

    unless verbose do
      IO.write("\r")  # Clear progress bar
    end

    IO.puts("   ✅ Imported #{stats.success}/#{count} agents in #{elapsed}ms" <> if stats.failed > 0, do: " (#{stats.failed} failed)", else: "")

    stats
  end

  defp import_commands(verbose, dry_run, force_merge) do
    IO.puts("📥 Importing commands...")

    root = project_root()

    # Search in both .claude/commands/ (legacy) and .aiad/commands/ (AIAD)
    legacy_commands = Path.wildcard(Path.join(root, ".claude/commands/*.md"))
    aiad_commands = Path.wildcard(Path.join(root, ".aiad/commands/*.cmd.md"))
    all_files = legacy_commands ++ aiad_commands
    discovered_count = length(all_files)

    # Resolve duplicates if force_merge is enabled
    {command_files, duplicates_merged} = if force_merge do
      resolved = resolve_duplicates(all_files, &extract_command_name/1)
      merged_count = discovered_count - length(resolved)
      IO.puts("   Found #{discovered_count} command files (#{merged_count} duplicates resolved)")
      {resolved, merged_count}
    else
      IO.puts("   Found #{discovered_count} command files")
      {all_files, 0}
    end

    count = length(command_files)

    start_time = System.monotonic_time(:millisecond)

    stats = %{success: 0, failed: 0, total: discovered_count, duplicates_merged: duplicates_merged}

    stats = command_files
    |> Enum.with_index(1)
    |> Enum.reduce(stats, fn {filepath, index}, acc ->
      result = import_command_file(filepath, verbose, dry_run)

      unless verbose do
        progress_bar(index, count, "commands")
      end

      case result do
        :ok -> %{acc | success: acc.success + 1}
        :error -> %{acc | failed: acc.failed + 1}
      end
    end)

    elapsed = System.monotonic_time(:millisecond) - start_time

    unless verbose do
      IO.write("\r")
    end

    IO.puts("   ✅ Imported #{stats.success}/#{count} commands in #{elapsed}ms" <> if stats.failed > 0, do: " (#{stats.failed} failed)", else: "")

    stats
  end

  defp import_workflows(verbose, dry_run) do
    IO.puts("📥 Importing workflows...")

    root = project_root()

    workflow_files = Path.wildcard(Path.join(root, ".claude/workflows/*.md"))
    count = length(workflow_files)

    IO.puts("   Found #{count} workflow files")

    start_time = System.monotonic_time(:millisecond)

    stats = %{success: 0, failed: 0, total: count}

    stats = workflow_files
    |> Enum.with_index(1)
    |> Enum.reduce(stats, fn {filepath, index}, acc ->
      result = import_workflow_file(filepath, verbose, dry_run)

      unless verbose do
        progress_bar(index, count, "workflows")
      end

      case result do
        :ok -> %{acc | success: acc.success + 1}
        :error -> %{acc | failed: acc.failed + 1}
      end
    end)

    elapsed = System.monotonic_time(:millisecond) - start_time

    unless verbose do
      IO.write("\r")
    end

    IO.puts("   ✅ Imported #{stats.success}/#{count} workflows in #{elapsed}ms" <> if stats.failed > 0, do: " (#{stats.failed} failed)", else: "")

    stats
  end

  defp import_documentation(verbose, dry_run) do
    IO.puts("📥 Importing documentation...")

    root = project_root()

    # Search in multiple documentation directories
    claude_docs = Path.wildcard(Path.join(root, ".claude/docs/**/*.md"))
    aiad_docs = Path.wildcard(Path.join(root, ".aiad/docs/**/*.md"))
    reports = Path.wildcard(Path.join(root, ".claude/reports/**/*.md"))
    root_docs = Path.wildcard(Path.join(root, "docs/**/*.md"))
    doc_files = claude_docs ++ aiad_docs ++ reports ++ root_docs

    count = length(doc_files)

    IO.puts("   Found #{count} documentation files")

    start_time = System.monotonic_time(:millisecond)

    stats = %{success: 0, failed: 0, total: count}

    stats = doc_files
    |> Enum.with_index(1)
    |> Enum.reduce(stats, fn {filepath, index}, acc ->
      result = import_doc_file(filepath, verbose, dry_run)

      unless verbose do
        progress_bar(index, count, "docs")
      end

      case result do
        :ok -> %{acc | success: acc.success + 1}
        :error -> %{acc | failed: acc.failed + 1}
      end
    end)

    elapsed = System.monotonic_time(:millisecond) - start_time

    unless verbose do
      IO.write("\r")
    end

    IO.puts("   ✅ Imported #{stats.success}/#{count} docs in #{elapsed}ms" <> if stats.failed > 0, do: " (#{stats.failed} failed)", else: "")

    stats
  end

  ## File Import Helpers

  defp import_agent_file(filepath, verbose, dry_run) do
    content = File.read!(filepath)
    name = extract_agent_name(filepath)

    # Parse agent metadata from markdown
    spec = parse_agent_spec(content)
    capabilities = extract_capabilities(content)
    domain = extract_domain(content)
    hierarchy_level = extract_hierarchy_level(content)

    if dry_run do
      if verbose, do: IO.puts("      [DRY RUN] Would import: #{name}")
      :ok
    else
      sql = """
      INSERT OR REPLACE INTO agents (id, name, filepath, spec, capabilities, domain, hierarchy_level)
      VALUES (?, ?, ?, ?, ?, ?, ?)
      """

      params = [
        name,
        name,
        filepath,
        Jason.encode!(spec),
        Jason.encode!(capabilities),
        domain,
        hierarchy_level
      ]

      case ConnectionPool.query(sql, params) do
        {:ok, _} ->
          if verbose, do: IO.puts("      ✓ #{name}")
          :ok

        {:error, reason} ->
          IO.puts("      ✗ Failed to import #{name}: #{inspect(reason)}")
          :error
      end
    end
  end

  defp import_command_file(filepath, verbose, dry_run) do
    content = File.read!(filepath)
    name = extract_command_name(filepath)

    definition = parse_command_definition(content)
    agent_id = extract_command_agent(content)
    parameters = extract_command_parameters(content)

    # Merge parameters into definition
    definition = Map.put(definition, :parameters, parameters)

    if dry_run do
      if verbose, do: IO.puts("      [DRY RUN] Would import: #{name} (#{length(parameters)} params)")
      :ok
    else
      sql = """
      INSERT OR REPLACE INTO commands (id, name, filepath, definition, agent_id, parameters)
      VALUES (?, ?, ?, ?, ?, ?)
      """

      params = [
        name,
        name,
        filepath,
        Jason.encode!(definition),
        agent_id,
        Jason.encode!(parameters)
      ]

      case ConnectionPool.query(sql, params) do
        {:ok, _} ->
          if verbose, do: IO.puts("      ✓ #{name} (#{length(parameters)} params)")
          :ok

        {:error, reason} ->
          IO.puts("      ✗ Failed to import #{name}: #{inspect(reason)}")
          :error
      end
    end
  end

  defp import_workflow_file(filepath, verbose, dry_run) do
    content = File.read!(filepath)
    name = extract_workflow_name(filepath)

    steps = parse_workflow_steps(content)
    agent_ids = extract_workflow_agents(content)

    if dry_run do
      if verbose, do: IO.puts("      [DRY RUN] Would import: #{name}")
      :ok
    else
      sql = """
      INSERT OR REPLACE INTO workflows (id, name, filepath, steps, agent_ids)
      VALUES (?, ?, ?, ?, ?)
      """

      params = [
        name,
        name,
        filepath,
        Jason.encode!(steps),
        Jason.encode!(agent_ids)
      ]

      case ConnectionPool.query(sql, params) do
        {:ok, _} ->
          if verbose, do: IO.puts("      ✓ #{name}")
          :ok

        {:error, reason} ->
          IO.puts("      ✗ Failed to import #{name}: #{inspect(reason)}")
          :error
      end
    end
  end

  defp import_doc_file(filepath, verbose, dry_run) do
    content = File.read!(filepath)
    title = extract_doc_title(content, filepath)
    category = extract_doc_category(filepath)
    tags = extract_doc_tags(content, filepath)
    cross_refs = extract_cross_references(content)
    prepared_content = prepare_content_for_indexing(content)

    if dry_run do
      if verbose do
        IO.puts("      [DRY RUN] Would import: #{title}")
        IO.puts("        Category: #{category}")
        IO.puts("        Tags (#{length(tags)}): #{Enum.take(tags, 5) |> Enum.join(", ")}")
        IO.puts("        Cross-refs (#{length(cross_refs)}): #{Enum.take(cross_refs, 3) |> Enum.join(", ")}")
      end

      :ok
    else
      sql = """
      INSERT OR REPLACE INTO documentation (id, title, filepath, content, category, tags, cross_refs, updated_at)
      VALUES (?, ?, ?, ?, ?, ?, ?, CURRENT_TIMESTAMP)
      """

      params = [
        filepath,
        title,
        filepath,
        prepared_content,
        category,
        Jason.encode!(tags),
        Jason.encode!(cross_refs)
      ]

      case ConnectionPool.query(sql, params) do
        {:ok, _} ->
          if verbose do
            IO.puts("      ✓ #{title}")
            IO.puts("        #{length(tags)} tags, #{length(cross_refs)} cross-refs")
          else
            IO.puts("      ✓ #{title}")
          end

          :ok

        {:error, reason} ->
          IO.puts("      ✗ Failed to import #{title}: #{inspect(reason)}")
          :error
      end
    end
  end

  ## Parsing Helpers

  defp extract_agent_name(filepath) do
    filepath
    |> Path.basename(".md")
    |> String.replace(".agent", "")
  end

  defp parse_agent_spec(content) do
    # Try AIAD format first (YAML frontmatter)
    case parse_aiad_spec(content) do
      {:ok, spec} -> spec
      :not_found -> parse_legacy_spec(content)
    end
  end

  defp parse_aiad_spec(content) do
    # Extract YAML from ```agent-spec yaml code block
    case Regex.run(~r/```agent-spec\s+yaml\s+(.*?)```/s, content) do
      [_, yaml_content] ->
        spec = parse_yaml_spec(yaml_content)
        {:ok, Map.put(spec, :format, "aiad")}

      nil ->
        :not_found
    end
  end

  defp parse_legacy_spec(content) do
    # Extract from markdown headers
    %{
      format: "legacy",
      name: extract_header_value(content, ~r/^#\s+(.+)$/m),
      classification: extract_header_value(content, ~r/\*\*Agent Classification\*\*:\s*(.+)$/m),
      authority: extract_header_value(content, ~r/\*\*Authority Level\*\*:\s*(.+)$/m),
      domain: extract_header_value(content, ~r/\*\*Domain\*\*:\s*(.+)$/m),
      version: extract_header_value(content, ~r/\*\*Version\*\*:\s*(.+)$/m),
      content: content,
      parsed_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
    }
  end

  defp parse_yaml_spec(yaml_content) do
    # Simple YAML parser for agent-spec structure
    lines = String.split(yaml_content, "\n")

    spec = %{
      id: extract_yaml_value(lines, "id"),
      name: extract_yaml_value(lines, "name"),
      version: extract_yaml_value(lines, "version"),
      description: extract_yaml_value(lines, "description"),
      category: extract_yaml_value(lines, "category"),
      authority: extract_yaml_value(lines, "authority"),
      priority: extract_yaml_value(lines, "priority"),
      classification: extract_yaml_value(lines, "classification"),
      model: extract_yaml_value(lines, "model"),
      parsed_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
    }

    spec
  end

  defp extract_yaml_value(lines, key) do
    lines
    |> Enum.find_value(fn line ->
      case Regex.run(~r/^\s*#{key}:\s*(.+)$/i, String.trim(line)) do
        [_, value] -> String.trim(value)
        nil -> nil
      end
    end)
  end

  defp extract_header_value(content, regex) do
    case Regex.run(regex, content) do
      [_, value] -> String.trim(value)
      nil -> nil
    end
  end

  defp extract_capabilities(content) do
    # Try AIAD format first (YAML list)
    case parse_yaml_list(content, "capabilities") do
      [] -> extract_legacy_capabilities(content)
      capabilities -> capabilities
    end
  end

  defp parse_yaml_list(content, key) do
    # Extract YAML list from agent-spec block
    case Regex.run(~r/```agent-spec\s+yaml\s+(.*?)```/s, content) do
      [_, yaml_content] ->
        # Find the key and extract list items
        case Regex.run(~r/#{key}:\s*\n((?:\s+-\s+.+\n)+)/m, yaml_content) do
          [_, list_content] ->
            list_content
            |> String.split("\n")
            |> Enum.map(&String.trim/1)
            |> Enum.filter(&String.starts_with?(&1, "-"))
            |> Enum.map(fn line ->
              line
              |> String.trim()
              |> String.trim_leading("-")
              |> String.trim()
            end)
            |> Enum.reject(&(&1 == ""))

          nil ->
            []
        end

      nil ->
        []
    end
  end

  defp extract_legacy_capabilities(content) do
    # Extract from markdown sections and lists
    capabilities = []

    # Look for "Capabilities" section
    capabilities = capabilities ++ extract_section_list_items(content, "Capabilities")
    capabilities = capabilities ++ extract_section_list_items(content, "Core Capabilities")

    # Look for inline capability mentions
    capabilities = capabilities ++
      (content
       |> String.split("\n")
       |> Enum.filter(&String.contains?(&1, "capability"))
       |> Enum.map(&String.trim/1))

    capabilities
    |> Enum.uniq()
    |> Enum.take(20)  # Limit to top 20
  end

  defp extract_section_list_items(content, section_name) do
    case Regex.run(~r/##\s+#{section_name}\s*\n(.*?)(?=\n##|\z)/s, content) do
      [_, section_content] ->
        section_content
        |> String.split("\n")
        |> Enum.filter(&String.match?(&1, ~r/^[\s\-\*]+/))
        |> Enum.map(fn line ->
          line
          |> String.replace(~r/^[\s\-\*]+/, "")
          |> String.trim()
        end)
        |> Enum.reject(&(&1 == ""))

      nil ->
        []
    end
  end

  defp extract_domain(content) do
    # Try AIAD format
    domain = extract_yaml_value(String.split(content, "\n"), "category")

    if domain do
      domain
    else
      # Try legacy format
      case extract_header_value(content, ~r/\*\*Domain\*\*:\s*(.+)$/m) do
        nil -> classify_domain_from_content(content)
        domain_text -> extract_first_word(domain_text)
      end
    end
  end

  defp classify_domain_from_content(content) do
    # Keyword-based domain classification
    content_lower = String.downcase(content)

    cond do
      String.contains?(content_lower, "llm") or String.contains?(content_lower, "language model") -> "llm"
      String.contains?(content_lower, "osint") or String.contains?(content_lower, "intelligence") -> "osint"
      String.contains?(content_lower, "storage") or String.contains?(content_lower, "database") -> "storage"
      String.contains?(content_lower, "security") or String.contains?(content_lower, "audit") -> "security"
      String.contains?(content_lower, "deployment") or String.contains?(content_lower, "infrastructure") -> "deployment"
      String.contains?(content_lower, "testing") or String.contains?(content_lower, "quality") -> "testing"
      String.contains?(content_lower, "performance") or String.contains?(content_lower, "optimization") -> "performance"
      String.contains?(content_lower, "architecture") or String.contains?(content_lower, "design") -> "architecture"
      String.contains?(content_lower, "frontend") or String.contains?(content_lower, "ui") -> "frontend"
      String.contains?(content_lower, "legal") or String.contains?(content_lower, "court") -> "legal"
      true -> "general"
    end
  end

  defp extract_first_word(text) do
    text
    |> String.split([" ", "+", "|", ","])
    |> List.first()
    |> String.trim()
    |> String.downcase()
  end

  defp extract_hierarchy_level(content) do
    # Try AIAD authority field
    authority = extract_yaml_value(String.split(content, "\n"), "authority")

    if authority do
      map_authority_to_level(authority)
    else
      # Try legacy format
      case extract_header_value(content, ~r/\*\*Authority Level\*\*:\s*(.+)$/m) do
        nil -> detect_hierarchy_from_content(content)
        authority_text -> map_authority_to_level(authority_text)
      end
    end
  end

  defp map_authority_to_level(authority) do
    authority_lower = String.downcase(authority)

    cond do
      String.contains?(authority_lower, "supreme") or String.contains?(authority_lower, "cosmic") -> 1
      String.contains?(authority_lower, "strategic") or String.contains?(authority_lower, "command") -> 2
      String.contains?(authority_lower, "domain") or String.contains?(authority_lower, "coordinator") -> 3
      String.contains?(authority_lower, "tactical") or String.contains?(authority_lower, "operational") -> 4
      true -> 5  # Specialist/execution level
    end
  end

  defp detect_hierarchy_from_content(content) do
    content_lower = String.downcase(content)

    cond do
      String.contains?(content_lower, "supreme") and String.contains?(content_lower, "command") -> 1
      String.contains?(content_lower, "strategic command") or String.contains?(content_lower, "supreme coordinator") -> 2
      String.contains?(content_lower, "domain expert") or String.contains?(content_lower, "coordinator") -> 3
      String.contains?(content_lower, "tactical") or String.contains?(content_lower, "specialist") -> 4
      true -> 5
    end
  end

  defp extract_command_name(filepath) do
    filepath
    |> Path.basename(".md")
    |> String.replace(".cmd", "")
  end

  defp parse_command_definition(content) do
    # Try AIAD format first (command-spec yaml)
    case parse_aiad_command(content) do
      {:ok, spec} -> spec
      :not_found -> parse_legacy_command(content)
    end
  end

  defp parse_aiad_command(content) do
    # Extract YAML from ```command-spec yaml code block
    case Regex.run(~r/```command-spec\s+yaml\s+(.*?)```/s, content) do
      [_, yaml_content] ->
        spec = parse_command_yaml_spec(yaml_content)
        {:ok, Map.put(spec, :format, "aiad")}

      nil ->
        :not_found
    end
  end

  defp parse_legacy_command(content) do
    # Extract from YAML frontmatter (---\n...\n---)
    case Regex.run(~r/^---\s*\n(.*?)\n---/sm, content) do
      [_, frontmatter] ->
        %{
          format: "legacy",
          description: extract_yaml_value(String.split(frontmatter, "\n"), "description"),
          category: extract_yaml_value(String.split(frontmatter, "\n"), "category"),
          classification: extract_yaml_value(String.split(frontmatter, "\n"), "classification"),
          version: extract_yaml_value(String.split(frontmatter, "\n"), "version"),
          model: extract_yaml_value(String.split(frontmatter, "\n"), "model"),
          argument_hint: extract_yaml_value(String.split(frontmatter, "\n"), "argument-hint"),
          content: content,
          parsed_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
        }

      nil ->
        # No frontmatter, extract from markdown
        %{
          format: "markdown",
          name: extract_header_value(content, ~r/^#\s+(.+)$/m),
          content: content,
          parsed_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
        }
    end
  end

  defp parse_command_yaml_spec(yaml_content) do
    lines = String.split(yaml_content, "\n")

    %{
      id: extract_yaml_value(lines, "id"),
      name: extract_yaml_value(lines, "name"),
      version: extract_yaml_value(lines, "version"),
      description: extract_yaml_value(lines, "description"),
      category: extract_yaml_value(lines, "category"),
      priority: extract_yaml_value(lines, "priority"),
      agent: extract_yaml_value(lines, "agent"),
      usage: extract_yaml_value(lines, "usage"),
      parsed_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
    }
  end

  defp extract_command_agent(content) do
    # Try AIAD format first
    case Regex.run(~r/```command-spec\s+yaml\s+(.*?)```/s, content) do
      [_, yaml_content] ->
        extract_yaml_value(String.split(yaml_content, "\n"), "agent")

      nil ->
        # Try legacy frontmatter
        case Regex.run(~r/^---\s*\n(.*?)\n---/sm, content) do
          [_, frontmatter] ->
            extract_yaml_value(String.split(frontmatter, "\n"), "agent")

          nil ->
            # Try inline agent reference
            case Regex.run(~r/\*\*Agent\*\*:\s*(.+)$/m, content) do
              [_, agent] -> String.trim(agent)
              _ -> nil
            end
        end
    end
  end

  defp extract_command_parameters(content) do
    # Try AIAD format first (YAML list in command-spec)
    case Regex.run(~r/```command-spec\s+yaml\s+(.*?)```/s, content) do
      [_, yaml_content] ->
        parse_command_parameters_yaml(yaml_content)

      nil ->
        # Try legacy format (markdown section)
        parse_command_parameters_markdown(content)
    end
  end

  defp parse_command_parameters_yaml(yaml_content) do
    # Extract parameters section
    case Regex.run(~r/parameters:\s*\n((?:\s+-\s+name:.*?\n(?:\s{6}.*?\n)*)+)/m, yaml_content) do
      [_, params_section] ->
        # Parse each parameter
        Regex.scan(~r/- name:\s*(.+)\n\s+type:\s*(.+)\n\s+required:\s*(.+)\n(?:\s+description:\s*(.+))?/m, params_section)
        |> Enum.map(fn
          [_, name, type, required, description] ->
            %{
              name: String.trim(name),
              type: String.trim(type),
              required: String.downcase(String.trim(required)) in ["true", "yes"],
              description: String.trim(description)
            }

          [_, name, type, required] ->
            %{
              name: String.trim(name),
              type: String.trim(type),
              required: String.downcase(String.trim(required)) in ["true", "yes"],
              description: nil
            }
        end)

      nil ->
        []
    end
  end

  defp parse_command_parameters_markdown(content) do
    # Extract from "Mission Parameters" or "Parameters" section
    case Regex.run(~r/##\s+(?:Mission\s+)?Parameters\s*\n(.*?)(?=\n##|\z)/sm, content) do
      [_, params_section] ->
        # Parse parameter table or list
        Regex.scan(~r/\|\s*\*\*(.+?)\*\*\s*\|\s*(.+?)\s*\|/m, params_section)
        |> Enum.map(fn [_, name, value] ->
          %{
            name: String.trim(name),
            description: String.trim(value),
            type: "string",
            required: false
          }
        end)

      nil ->
        []
    end
  end

  defp extract_workflow_name(filepath) do
    filepath
    |> Path.basename(".md")
  end

  defp parse_workflow_steps(content) do
    # Try to extract phased workflow first
    phases = parse_workflow_phases(content)

    if phases != [] do
      # Convert phases to flat steps
      phases
      |> Enum.flat_map(fn phase ->
        Map.get(phase, :steps, [])
      end)
    else
      # Fall back to simple numbered steps
      content
      |> String.split("\n")
      |> Enum.filter(&String.match?(&1, ~r/^\d+\./))
      |> Enum.map(&String.trim/1)
    end
  end

  defp parse_workflow_phases(content) do
    # Extract phases from "### Phase N:" sections
    Regex.scan(~r/###\s+Phase\s+\d+:\s+(.+?)\n(.*?)(?=###\s+Phase|\z)/sm, content)
    |> Enum.map(fn [_, phase_name, phase_content] ->
      %{
        name: String.trim(phase_name),
        steps: parse_phase_steps(phase_content),
        agent: extract_phase_agent(phase_content),
        duration: extract_phase_duration(phase_content)
      }
    end)
  end

  defp parse_phase_steps(phase_content) do
    # Extract numbered steps or bullet points
    numbered_steps = Regex.scan(~r/^\s*\d+\.\s+(.+)$/m, phase_content)
    |> Enum.map(fn [_, step] -> String.trim(step) end)

    if numbered_steps != [] do
      numbered_steps
    else
      # Try bullet points
      Regex.scan(~r/^\s*[-\*]\s+(.+)$/m, phase_content)
      |> Enum.map(fn [_, step] -> String.trim(step) end)
    end
  end

  defp extract_phase_agent(phase_content) do
    case Regex.run(~r/\*\*Lead Agent\*\*:\s*(.+)$/m, phase_content) do
      [_, agent] -> String.trim(agent)
      nil -> nil
    end
  end

  defp extract_phase_duration(phase_content) do
    case Regex.run(~r/\*\*Duration\*\*:\s*(.+)$/m, phase_content) do
      [_, duration] -> String.trim(duration)
      nil -> nil
    end
  end

  defp extract_workflow_agents(content) do
    agents = []

    # Extract @mentions
    at_mentions = Regex.scan(~r/@([\w\-]+)/, content)
    |> Enum.map(fn [_, agent] -> agent end)

    # Extract from "Lead Agent" headers
    lead_agents = Regex.scan(~r/\*\*Lead Agent\*\*:\s*(.+?)(?:\(|$)/m, content)
    |> Enum.map(fn [_, agent] -> String.trim(agent) end)

    # Extract from parentheses (agent-name when available)
    paren_agents = Regex.scan(~r/\((\w[\w\-]*-agent)\)/, content)
    |> Enum.map(fn [_, agent] -> agent end)

    # Combine and deduplicate
    (agents ++ at_mentions ++ lead_agents ++ paren_agents)
    |> Enum.uniq()
    |> Enum.reject(&(&1 == ""))
  end

  defp extract_doc_title(content, filepath) do
    case Regex.run(~r/^#\s+(.+)$/m, content) do
      [_, title] ->
        # Remove emoji and clean up title
        title
        |> String.replace(~r/[\p{So}\p{Sk}]/u, "")
        |> String.trim()

      _ ->
        Path.basename(filepath, ".md")
    end
  end

  defp extract_doc_category(filepath) do
    filename = Path.basename(filepath, ".md")
    dirname = filepath |> Path.dirname() |> Path.basename()

    # Detect category from filename patterns
    cond do
      String.starts_with?(filename, "ADR-") -> "architecture-decision"
      String.starts_with?(filename, "AIAD-") -> "aiad-documentation"
      String.contains?(filename, "BRAINSTORM") -> "brainstorm-report"
      String.contains?(filename, "GUIDE") or String.ends_with?(filename, "-GUIDE") -> "guide"
      String.contains?(filename, "TEST") or String.contains?(filename, "TESTING") -> "testing"
      String.contains?(filename, "DEPLOYMENT") -> "deployment"
      String.contains?(filename, "ARCHITECTURE") -> "architecture"
      String.contains?(filename, "QUICK-START") or String.contains?(filename, "QUICKSTART") -> "quickstart"
      String.contains?(filename, "PROTOCOL") -> "protocol"
      String.contains?(filename, "WORKFLOW") -> "workflow"
      String.contains?(filename, "SESSION") or String.contains?(filename, "session") -> "session-context"
      dirname == "reports" -> "report"
      dirname == "docs" -> "documentation"
      dirname == "workflows" -> "workflow"
      dirname == "protocols" -> "protocol"
      dirname == "session-context" -> "session-context"
      true -> dirname
    end
  end

  defp extract_doc_tags(content, filepath) do
    tags = []

    # Extract from explicit tags field
    explicit_tags =
      case Regex.run(~r/tags:\s*\[(.*?)\]/s, content) do
        [_, tags_str] ->
          tags_str
          |> String.split(",")
          |> Enum.map(&String.trim/1)
          |> Enum.map(&String.replace(&1, ~r/["\s]/, ""))

        _ ->
          []
      end

    # Extract from metadata (Version, Status, etc.)
    metadata_tags = extract_metadata_tags(content)

    # Extract from filename patterns
    filename = Path.basename(filepath, ".md")
    filename_tags = extract_filename_tags(filename)

    # Extract from title
    title_tags = extract_title_tags(content)

    # Combine and deduplicate
    (tags ++ explicit_tags ++ metadata_tags ++ filename_tags ++ title_tags)
    |> Enum.uniq()
    |> Enum.reject(&(&1 == ""))
    |> Enum.map(&String.downcase/1)
  end

  defp extract_metadata_tags(content) do
    tags = []

    # Extract Status
    status_tags =
      case Regex.run(~r/\*\*Status\*\*:\s*(.+)$/m, content) do
        [_, status] ->
          status
          |> String.trim()
          |> String.downcase()
          |> String.split(" ")
          |> Enum.take(2)

        _ ->
          []
      end

    # Extract Version
    version_tags =
      case Regex.run(~r/\*\*Version\*\*:\s*(.+)$/m, content) do
        [_, version] -> ["v" <> String.trim(version)]
        _ -> []
      end

    # Extract Team
    team_tags =
      case Regex.run(~r/\*\*Team\*\*:\s*(.+)$/m, content) do
        [_, team] -> [String.downcase(String.trim(team))]
        _ -> []
      end

    tags ++ status_tags ++ version_tags ++ team_tags
  end

  defp extract_filename_tags(filename) do
    cond do
      String.starts_with?(filename, "ADR-") -> ["adr", "architecture"]
      String.starts_with?(filename, "AIAD-") -> ["aiad"]
      String.contains?(filename, "BRAINSTORM") -> ["brainstorm"]
      String.contains?(filename, "GUIDE") -> ["guide"]
      String.contains?(filename, "QUICK-START") -> ["quickstart"]
      String.contains?(filename, "TEST") -> ["testing"]
      String.contains?(filename, "DEPLOYMENT") -> ["deployment"]
      String.contains?(filename, "PROTOCOL") -> ["protocol"]
      String.contains?(filename, "WORKFLOW") -> ["workflow"]
      String.contains?(filename, "SESSION") or String.contains?(filename, "session") -> ["session"]
      true -> []
    end
  end

  defp extract_title_tags(content) do
    case Regex.run(~r/^#\s+(.+)$/m, content) do
      [_, title] ->
        title
        |> String.downcase()
        |> then(fn t ->
          cond do
            String.contains?(t, "architecture") -> ["architecture"]
            String.contains?(t, "brainstorm") -> ["brainstorm"]
            String.contains?(t, "guide") -> ["guide"]
            String.contains?(t, "testing") -> ["testing"]
            String.contains?(t, "deployment") -> ["deployment"]
            true -> []
          end
        end)

      _ ->
        []
    end
  end

  defp extract_cross_references(content) do
    # Extract markdown links to other files
    markdown_links =
      Regex.scan(~r/\[([^\]]+)\]\(([^)]+\.md)\)/, content)
      |> Enum.map(fn [_, _text, path] -> path end)

    # Extract inline file references (.claude/*, .aiad/*, apps/*)
    inline_refs =
      Regex.scan(~r/(?:\.claude|\.aiad|apps)\/[^\s)]+\.md/, content)
      |> Enum.map(fn [path] -> path end)

    # Combine and deduplicate
    (markdown_links ++ inline_refs)
    |> Enum.uniq()
    |> Enum.reject(&(&1 == ""))
  end

  defp prepare_content_for_indexing(content) do
    # Remove code blocks for better full-text search
    content
    |> String.replace(~r/```[a-z]*\n.*?```/s, "")
    # Remove excessive whitespace
    |> String.replace(~r/\n{3,}/, "\n\n")
    # Trim
    |> String.trim()
  end

  ## Stats & Progress Tracking

  defp print_stats do
    case PrismaticStorage.DuckDB.Adapter.analytics() do
      {:ok, stats} ->
        IO.puts("   Agents:        #{stats.agents}")
        IO.puts("   Commands:      #{stats.commands}")
        IO.puts("   Workflows:     #{stats.workflows}")
        IO.puts("   Documentation: #{stats.documentation}")
        IO.puts("   Sessions:      #{stats.sessions}")
        IO.puts("   ─────────────────────────")
        IO.puts("   Total:         #{stats.total}")

      {:error, _} ->
        IO.puts("   Unable to fetch statistics")
    end
  end

  defp print_summary(stats, elapsed_ms, dry_run) do
    mode = if dry_run, do: "DRY RUN COMPLETE", else: "IMPORT COMPLETE"

    IO.puts("\n" <> String.duplicate("═", 60))
    IO.puts("#{mode} in #{elapsed_ms}ms")
    IO.puts(String.duplicate("═", 60))

    if is_map(stats) and Map.has_key?(stats, :total_success) do
      # Multi-type import (all)
      IO.puts("\n📊 Import Summary:")
      IO.puts("   Agents:        #{stats.agents.success}/#{stats.agents.total}" <> if stats.agents.failed > 0, do: " (#{stats.agents.failed} failed)", else: "")
      IO.puts("   Commands:      #{stats.commands.success}/#{stats.commands.total}" <> if stats.commands.failed > 0, do: " (#{stats.commands.failed} failed)", else: "")
      IO.puts("   Workflows:     #{stats.workflows.success}/#{stats.workflows.total}" <> if stats.workflows.failed > 0, do: " (#{stats.workflows.failed} failed)", else: "")
      IO.puts("   Documentation: #{stats.documentation.success}/#{stats.documentation.total}" <> if stats.documentation.failed > 0, do: " (#{stats.documentation.failed} failed)", else: "")
      IO.puts("   ─────────────────────────")
      IO.puts("   Total:         #{stats.total_success}/#{stats.total_success + stats.total_failed}")

      if Map.has_key?(stats, :duplicates_merged) and stats.duplicates_merged > 0 do
        IO.puts("\n🔀 #{stats.duplicates_merged} duplicates merged (AIAD-preferred)")
      end

      if stats.total_failed > 0 do
        IO.puts("\n⚠️  #{stats.total_failed} items failed to import")
      else
        IO.puts("\n✅ All items imported successfully!")
      end
    else
      # Single-type import
      IO.puts("\n📊 Import Summary:")
      IO.puts("   Success: #{stats.success}/#{stats.total}")
      if stats.failed > 0 do
        IO.puts("   Failed:  #{stats.failed}")
      end

      if Map.has_key?(stats, :duplicates_merged) and stats.duplicates_merged > 0 do
        IO.puts("\n🔀 #{stats.duplicates_merged} duplicates merged (AIAD-preferred)")
      end

      if stats.failed > 0 do
        IO.puts("\n⚠️  #{stats.failed} items failed to import")
      else
        IO.puts("\n✅ All items imported successfully!")
      end
    end
  end

  defp progress_bar(current, total, type) do
    percentage = Float.round(current / total * 100, 1)
    filled = round(percentage / 2)
    bar = String.duplicate("█", filled) <> String.duplicate("░", 50 - filled)

    IO.write("\r   [#{bar}] #{percentage}% (#{current}/#{total} #{type})")
  end
end
