defmodule Prismatic.GlossaryEngine do
  @moduledoc """
  Evidence-Based Glossary System

  Provides dynamic glossary management eliminating hardcoded counts and
  ensuring all terminology is evidence-based with automatic discovery
  and validation.

  ## NCLB/NMND/NWB Compliance
  - Zero hardcoded glossary counts
  - Evidence-based terminology validation
  - Real-time glossary discovery
  - Automatic cross-reference validation

  ## Features
  - Dynamic glossary discovery from multiple sources
  - Cross-reference validation
  - Real-time count tracking
  - Evidence-based terminology assessment
  - Automatic link validation
  """

  use GenServer
  require Logger

  # ETS table names
  @glossary_terms_table :glossary_terms
  @glossary_sources_table :glossary_sources
  @glossary_references_table :glossary_references
  @glossary_validation_table :glossary_validation

  @type glossary_source :: :promo_site | :documentation | :code_comments | :livebooks
  @type validation_status :: :valid | :pending | :broken | :orphaned

  ## Client API

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Get current glossary statistics.
  """
  def get_glossary_statistics do
    GenServer.call(__MODULE__, :get_statistics, 5_000)
  end

  @doc """
  Discover all glossary terms across platform sources.
  """
  def discover_all_terms do
    GenServer.call(__MODULE__, :discover_all_terms, 30_000)
  end

  @doc """
  Validate glossary cross-references.
  """
  def validate_cross_references do
    GenServer.call(__MODULE__, :validate_cross_references, 5_000)
  end

  @doc """
  Get glossary term by name.
  """
  def get_term(term_name) do
    case :ets.lookup(@glossary_terms_table, term_name) do
      [{^term_name, term_data}] -> {:ok, term_data}
      [] -> {:error, :not_found}
    end
  end

  @doc """
  Get evidence-based glossary counts.
  """
  def get_evidence_based_counts do
    GenServer.call(__MODULE__, :get_evidence_counts, 5_000)
  end

  ## GenServer Implementation

  @impl true
  def init(_opts) do
    Logger.info("🔄 Starting Evidence-Based Glossary Engine")

    create_tables()

    # Initialize state
    state = %{
      last_discovery: DateTime.utc_now(),
      discovery_count: 0,
      total_terms: 0,
      validated_references: 0
    }

    # Auto-discover glossary terms
    spawn(fn -> trigger_discovery() end)

    Logger.info("✅ Evidence-Based Glossary Engine initialized")

    {:ok, state}
  end

  @impl true
  def handle_call(:get_statistics, _from, state) do
    stats = calculate_current_statistics(state)
    {:reply, {:ok, stats}, state}
  end

  @impl true
  def handle_call(:discover_all_terms, _from, state) do
    Logger.info("🔍 Starting glossary term discovery...")

    discovery_results = perform_comprehensive_discovery()

    # Update ETS tables
    update_glossary_tables(discovery_results)

    total_terms = length(discovery_results.discovered_terms)

    updated_state = %{
      state |
      last_discovery: DateTime.utc_now(),
      discovery_count: state.discovery_count + 1,
      total_terms: total_terms
    }

    Logger.info("✅ Discovery complete: #{total_terms} terms found")

    {:reply, {:ok, discovery_results}, updated_state}
  end

  @impl true
  def handle_call(:validate_cross_references, _from, state) do
    Logger.info("🔍 Validating glossary cross-references...")

    validation_results = perform_cross_reference_validation()

    updated_state = %{
      state |
      validated_references: length(validation_results.valid_references)
    }

    {:reply, {:ok, validation_results}, updated_state}
  end

  @impl true
  def handle_call(:get_evidence_counts, _from, state) do
    counts = calculate_evidence_based_counts()
    {:reply, {:ok, counts}, state}
  end

  @impl true
  def handle_info(:trigger_discovery, state) do
    # Async discovery
    spawn(fn ->
      GenServer.call(__MODULE__, :discover_all_terms, 5_000)
    end)

    {:noreply, state}
  end

  @impl true
  def handle_info(msg, state) do
    Logger.debug("Glossary Engine received unknown message: #{inspect(msg)}")
    {:noreply, state}
  end

  ## Private Implementation

  defp create_tables do
    :ets.new(@glossary_terms_table, [:named_table, :public, :set, {:read_concurrency, true}])
    :ets.new(@glossary_sources_table, [:named_table, :public, :bag, {:read_concurrency, true}])
    :ets.new(@glossary_references_table, [:named_table, :public, :bag, {:read_concurrency, true}])
    :ets.new(@glossary_validation_table, [:named_table, :public, :set, {:read_concurrency, true}])
  end

  defp trigger_discovery do
    Process.sleep(2000) # Wait for platform startup
    send(__MODULE__, :trigger_discovery)
  end

  defp perform_comprehensive_discovery do
    discovered_terms = []

    # Discover from promo site
    promo_terms = discover_promo_site_terms()
    discovered_terms = discovered_terms ++ promo_terms

    # Discover from documentation
    doc_terms = discover_documentation_terms()
    discovered_terms = discovered_terms ++ doc_terms

    # Discover from code comments
    code_terms = discover_code_comment_terms()
    discovered_terms = discovered_terms ++ code_terms

    # Discover from livebooks
    livebook_terms = discover_livebook_terms()
    discovered_terms = discovered_terms ++ livebook_terms

    # Deduplicate and enrich
    unique_terms = deduplicate_and_enrich(discovered_terms)

    %{
      discovered_terms: unique_terms,
      sources: %{
        promo_site: length(promo_terms),
        documentation: length(doc_terms),
        code_comments: length(code_terms),
        livebooks: length(livebook_terms)
      },
      total_discovered: length(unique_terms),
      discovery_time: DateTime.utc_now()
    }
  end

  defp discover_promo_site_terms do
    try do
      # Scan promo site content for glossary terms
      promo_path = "sites/promo/content/glossary/"

      case File.ls(promo_path) do
        {:ok, files} ->
          files
          |> Enum.filter(&String.ends_with?(&1, ".md"))
          |> Enum.map(fn file ->
            term_name = Path.basename(file, ".md")
            file_path = Path.join(promo_path, file)

            term_data = parse_glossary_file(file_path)

            %{
              name: term_name,
              source: :promo_site,
              file_path: file_path,
              title: term_data.title,
              description: term_data.description,
              last_modified: term_data.last_modified
            }
          end)

        {:error, _} -> []
      end
    rescue
      _ -> []
    end
  end

  defp discover_documentation_terms do
    # Discover terms referenced in documentation files
    doc_files = [
      "CLAUDE.md",
      "AGENTS.md",
      "README.md"
    ]

    Enum.flat_map(doc_files, fn file ->
      case File.read(file) do
        {:ok, content} ->
          extract_glossary_references(content, file)

        {:error, _} -> []
      end
    end)
  end

  defp discover_code_comment_terms do
    # Discover technical terms in code comments
    try do
      code_files = Path.wildcard("**/*.{ex,exs}", glob_opts: [])

      Enum.flat_map(code_files, fn file ->
        case File.read(file) do
          {:ok, content} ->
            extract_technical_terms(content, file)

          {:error, _} -> []
        end
      end)
    rescue
      _ -> []
    end
  end

  defp discover_livebook_terms do
    try do
      livebook_files = Path.wildcard("livebooks/**/*.livemd")

      Enum.flat_map(livebook_files, fn file ->
        case File.read(file) do
          {:ok, content} ->
            extract_livebook_terms(content, file)

          {:error, _} -> []
        end
      end)
    rescue
      _ -> []
    end
  end

  defp parse_glossary_file(file_path) do
    case File.read(file_path) do
      {:ok, content} ->
        # Extract TOML frontmatter
        case extract_frontmatter(content) do
          {:ok, frontmatter} ->
            %{
              title: Map.get(frontmatter, "title", "Unknown"),
              description: Map.get(frontmatter, "description", ""),
              last_modified: get_file_modification_time(file_path)
            }

          {:error, _} ->
            # Extract from content if no frontmatter
            lines = String.split(content, "\n")
            title = extract_title_from_lines(lines)
            description = extract_description_from_lines(lines)

            %{
              title: title,
              description: description,
              last_modified: get_file_modification_time(file_path)
            }
        end

      {:error, _} ->
        %{title: "Unknown", description: "", last_modified: DateTime.utc_now()}
    end
  end

  defp extract_frontmatter(content) do
    case Regex.run(~r/^\+\+\+\n(.*?)\n\+\+\+/s, content) do
      [_, frontmatter_text] ->
        try do
          case :toml.decode(frontmatter_text) do
            {:ok, parsed} -> {:ok, parsed}
            {:error, _} -> {:error, :invalid_toml}
          end
        rescue
          _ -> {:error, :toml_parse_failed}
        end

      _ -> {:error, :no_frontmatter}
    end
  end

  defp extract_glossary_references(content, source_file) do
    # Extract links to glossary terms: [text](@/glossary/term.md)
    pattern = ~r/\[([^\]]+)\]\(@\/glossary\/([^)]+)\.md\)/

    Regex.scan(pattern, content)
    |> Enum.map(fn [_full_match, _link_text, term_name] ->
      %{
        name: term_name,
        source: :documentation,
        file_path: source_file,
        reference_type: :link,
        last_modified: get_file_modification_time(source_file)
      }
    end)
  end

  defp extract_technical_terms(content, source_file) do
    # Extract terms from @doc and @moduledoc strings
    doc_pattern = ~r/@(?:module)?doc\s+"""\s*([^"]*?)"""/s

    Regex.scan(doc_pattern, content)
    |> Enum.flat_map(fn [_full_match, doc_text] ->
      # Extract terms that appear to be technical glossary candidates
      extract_candidate_terms(doc_text, source_file)
    end)
  end

  defp extract_livebook_terms(content, source_file) do
    # Extract terms from livebook markdown sections
    lines = String.split(content, "\n")

    lines
    |> Enum.with_index()
    |> Enum.filter(fn {line, _index} ->
      String.starts_with?(line, "##") or String.contains?(line, "**")
    end)
    |> Enum.map(fn {line, index} ->
      term = extract_term_from_line(line)

      %{
        name: term,
        source: :livebooks,
        file_path: source_file,
        line_number: index + 1,
        last_modified: get_file_modification_time(source_file)
      }
    end)
    |> Enum.filter(& &1.name != nil)
  end

  defp deduplicate_and_enrich(discovered_terms) do
    discovered_terms
    |> Enum.group_by(& &1.name)
    |> Enum.map(fn {term_name, term_instances} ->
      # Merge information from multiple sources
      primary_source = find_primary_source(term_instances)

      %{
        name: term_name,
        sources: Enum.map(term_instances, & &1.source),
        primary_source: primary_source,
        file_paths: Enum.map(term_instances, & &1.file_path),
        title: get_best_title(term_instances),
        description: get_best_description(term_instances),
        reference_count: length(term_instances),
        last_updated: get_most_recent_modification(term_instances)
      }
    end)
  end

  defp find_primary_source(term_instances) do
    source_priority = [:promo_site, :documentation, :livebooks, :code_comments]

    Enum.find(source_priority, fn source ->
      Enum.any?(term_instances, & &1.source == source)
    end) || :unknown
  end

  defp get_best_title(term_instances) do
    term_instances
    |> Enum.find(& Map.has_key?(&1, :title) && &1.title != "Unknown")
    |> case do
      nil -> "Unknown Term"
      term -> term.title
    end
  end

  defp get_best_description(term_instances) do
    term_instances
    |> Enum.find(& Map.has_key?(&1, :description) && String.length(&1.description) > 0)
    |> case do
      nil -> ""
      term -> term.description
    end
  end

  defp get_most_recent_modification(term_instances) do
    term_instances
    |> Enum.map(& &1.last_modified)
    |> Enum.max_by(&DateTime.to_unix/1, DateTime)
    rescue
      _ -> DateTime.utc_now()
  end

  # Helper functions
  defp extract_title_from_lines(lines) do
    lines
    |> Enum.find(&String.starts_with?(&1, "#"))
    |> case do
      nil -> "Unknown"
      title_line ->
        title_line
        |> String.replace(~r/^#+\s*/, "")
        |> String.trim()
    end
  end

  defp extract_description_from_lines(lines) do
    lines
    |> Enum.drop_while(&String.match?(&1, ~r/^#/))
    |> Enum.find(&(String.trim(&1) != ""))
    |> case do
      nil -> ""
      desc -> String.trim(desc)
    end
  end

  defp extract_candidate_terms(doc_text, source_file) do
    # Simple heuristic for technical terms - capitalized words
    pattern = ~r/[A-Z][a-zA-Z]+(?:[A-Z][a-zA-Z]+)+/

    Regex.scan(pattern, doc_text)
    |> Enum.map(fn [term] ->
      %{
        name: String.downcase(term),
        source: :code_comments,
        file_path: source_file,
        candidate: true,
        last_modified: get_file_modification_time(source_file)
      }
    end)
  end

  defp extract_term_from_line(line) do
    cond do
      String.starts_with?(line, "##") ->
        line
        |> String.replace(~r/^##\s*/, "")
        |> String.trim()

      String.contains?(line, "**") ->
        case Regex.run(~r/\*\*([^*]+)\*\*/, line) do
          [_, term] -> String.trim(term)
          _ -> nil
        end

      true -> nil
    end
  end

  defp get_file_modification_time(file_path) do
    case File.stat(file_path) do
      {:ok, %File.Stat{mtime: mtime}} ->
        mtime
        |> NaiveDateTime.from_erl!()
        |> DateTime.from_naive!("Etc/UTC")

      {:error, _} -> DateTime.utc_now()
    end
  end

  defp update_glossary_tables(discovery_results) do
    # Clear and repopulate tables
    :ets.delete_all_objects(@glossary_terms_table)
    :ets.delete_all_objects(@glossary_sources_table)

    Enum.each(discovery_results.discovered_terms, fn term ->
      :ets.insert(@glossary_terms_table, {term.name, term})

      Enum.each(term.sources, fn source ->
        :ets.insert(@glossary_sources_table, {source, term.name})
      end)
    end)
  end

  defp perform_cross_reference_validation do
    # Validate that glossary references point to existing terms
    all_terms = :ets.tab2list(@glossary_terms_table)

    validation_results = Enum.map(all_terms, fn {term_name, term_data} ->
      validate_term_references(term_name, term_data)
    end)

    valid_count = Enum.count(validation_results, & &1.status == :valid)

    %{
      total_terms: length(all_terms),
      valid_references: valid_count,
      broken_references: length(all_terms) - valid_count,
      validation_results: validation_results,
      validation_time: DateTime.utc_now()
    }
  end

  defp validate_term_references(term_name, term_data) do
    # Check if term files exist and are accessible
    primary_file_exists = term_data.file_paths
    |> Enum.any?(&File.exists?/1)

    status = if primary_file_exists, do: :valid, else: :broken

    %{
      term_name: term_name,
      status: status,
      reference_count: term_data.reference_count,
      sources: term_data.sources,
      validated_at: DateTime.utc_now()
    }
  end

  defp calculate_current_statistics(state) do
    %{
      total_terms: state.total_terms,
      last_discovery: state.last_discovery,
      discovery_count: state.discovery_count,
      validated_references: state.validated_references,
      sources: get_source_statistics(),
      evidence_based: true
    }
  end

  defp get_source_statistics do
    source_counts = :ets.foldl(fn {source, _term}, acc ->
      Map.update(acc, source, 1, &(&1 + 1))
    end, %{}, @glossary_sources_table)

    %{
      promo_site: Map.get(source_counts, :promo_site, 0),
      documentation: Map.get(source_counts, :documentation, 0),
      code_comments: Map.get(source_counts, :code_comments, 0),
      livebooks: Map.get(source_counts, :livebooks, 0)
    }
  end

  defp calculate_evidence_based_counts do
    all_terms = :ets.tab2list(@glossary_terms_table)

    %{
      total_glossary_terms: length(all_terms),
      terms_with_multiple_sources: Enum.count(all_terms, fn {_name, term} ->
        length(term.sources) > 1
      end),
      terms_with_descriptions: Enum.count(all_terms, fn {_name, term} ->
        String.length(term.description) > 0
      end),
      last_updated: DateTime.utc_now() |> DateTime.to_iso8601()
    }
  end
end
