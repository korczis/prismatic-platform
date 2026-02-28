defmodule PrismaticWeb.Lab.GlossaryParser do
  @moduledoc """
  Parser for glossary term markdown files with YAML frontmatter.

  Handles parsing of the 602 enhanced glossary terms from the promo site,
  extracting both frontmatter metadata and markdown content for analysis.

  Authority: COSMIC CLEARANCE
  Enforcement: NO MERCY, NO DOUBTS
  Integration: Trinity Gate compliant, NABLA axiom verified
  """

  @doc """
  Parse a single glossary term markdown file.
  Returns structured term data with frontmatter and content.
  """
  @spec parse_term(String.t()) :: {:ok, map()} | {:error, String.t()}
  def parse_term(file_path) do
    with {:ok, content} <- File.read(file_path),
         {:ok, {frontmatter, markdown_content}} <- split_frontmatter(content),
         {:ok, parsed_frontmatter} <- parse_frontmatter(frontmatter) do
      term_id = extract_term_id(file_path)

      term = %{
        id: term_id,
        file_path: file_path,
        title: Map.get(parsed_frontmatter, "title", ""),
        weight: Map.get(parsed_frontmatter, "weight", 0),

        # Extract [extra] section
        category: get_in(parsed_frontmatter, ["extra", "category"]) || "unknown",
        description: get_in(parsed_frontmatter, ["extra", "description"]) || "",
        keywords: get_in(parsed_frontmatter, ["extra", "keywords"]) || [],
        abbreviation: get_in(parsed_frontmatter, ["extra", "abbreviation"]) || "",
        related_terms: get_in(parsed_frontmatter, ["extra", "related_terms"]) || [],
        related_apps: get_in(parsed_frontmatter, ["extra", "related_apps"]) || [],
        domain: get_in(parsed_frontmatter, ["extra", "domain"]) || "unknown",
        complexity: get_in(parsed_frontmatter, ["extra", "complexity"]) || "unknown",
        stability: get_in(parsed_frontmatter, ["extra", "stability"]) || "unknown",
        since_generation: get_in(parsed_frontmatter, ["extra", "since_generation"]) || 1,

        # Boolean flags
        beam_related: get_in(parsed_frontmatter, ["extra", "beam_related"]) || false,
        otp_behaviour: get_in(parsed_frontmatter, ["extra", "otp_behaviour"]) || false,
        phoenix_component: get_in(parsed_frontmatter, ["extra", "phoenix_component"]) || false,
        security_relevant: get_in(parsed_frontmatter, ["extra", "security_relevant"]) || false,
        compliance_relevant: get_in(parsed_frontmatter, ["extra", "compliance_relevant"]) || false,
        osint_relevant: get_in(parsed_frontmatter, ["extra", "osint_relevant"]) || false,
        performance_critical: get_in(parsed_frontmatter, ["extra", "performance_critical"]) || false,

        # Implementation details
        elixir_module: get_in(parsed_frontmatter, ["extra", "elixir_module"]),

        # Dates and versioning
        date_created: get_in(parsed_frontmatter, ["extra", "date_created"]),
        date_updated: get_in(parsed_frontmatter, ["extra", "date_updated"]),
        version: get_in(parsed_frontmatter, ["extra", "version"]) || "1.0.0",

        # Statistics (for terms that have them)
        agent_count: get_in(parsed_frontmatter, ["extra", "agent_count"]),
        tier_levels: get_in(parsed_frontmatter, ["extra", "tier_levels"]) || [],
        domains_covered: get_in(parsed_frontmatter, ["extra", "domains_covered"]),

        # Raw content for analysis
        content: String.trim(markdown_content),
        raw_frontmatter: parsed_frontmatter,

        # Computed fields
        content_length: String.length(String.trim(markdown_content)),
        last_modified: get_file_mtime(file_path),
        checksum: generate_content_checksum(content)
      }

      {:ok, term}
    else
      {:error, reason} ->
        {:error, "Failed to parse #{file_path}: #{reason}"}
    end
  end

  @doc """
  Parse multiple glossary files in a directory.
  Returns a list of successfully parsed terms.
  """
  @spec parse_directory(String.t()) :: {:ok, list(map())} | {:error, String.t()}
  def parse_directory(directory_path) do
    case File.ls(directory_path) do
      {:ok, files} ->
        terms =
          files
          |> Enum.filter(&String.ends_with?(&1, ".md"))
          |> Enum.map(&Path.join(directory_path, &1))
          |> Enum.map(&parse_term/1)
          |> Enum.filter(fn
            {:ok, _} -> true
            _ -> false
          end)
          |> Enum.map(fn {:ok, term} -> term end)

        {:ok, terms}

      {:error, reason} ->
        {:error, "Failed to list directory #{directory_path}: #{reason}"}
    end
  end

  @doc """
  Validate the structure and content of a glossary term.
  Returns validation results with any issues found.
  """
  @spec validate_term(map()) :: {:ok, map()} | {:error, list(String.t())}
  def validate_term(term) do
    errors = []

    # Required field validation
    errors = validate_required_fields(term, errors)

    # Content validation
    errors = validate_content_structure(term, errors)

    # Cross-reference validation
    errors = validate_cross_references(term, errors)

    # Metadata consistency validation
    errors = validate_metadata_consistency(term, errors)

    if errors == [] do
      quality_score = calculate_quality_score(term)
      recommendations = generate_recommendations(term)

      {:ok,
       %{
         valid: true,
         quality_score: quality_score,
         recommendations: recommendations,
         validation_timestamp: DateTime.utc_now()
       }}
    else
      {:error, errors}
    end
  end

  @doc """
  Extract all cross-references from term content.
  Returns list of referenced term IDs.
  """
  @spec extract_cross_references(String.t()) :: list(String.t())
  def extract_cross_references(content) do
    # Pattern matches: @/glossary/term-id.md or @/glossary/term-id/
    patterns = [
      ~r/@\/glossary\/([a-z0-9\-_]+)\.md/,
      ~r/@\/glossary\/([a-z0-9\-_]+)\//
    ]

    patterns
    |> Enum.flat_map(fn pattern ->
      pattern
      |> Regex.scan(content, capture: :all_but_first)
      |> List.flatten()
    end)
    |> Enum.uniq()
  end

  @doc """
  Generate term statistics from parsed content.
  """
  @spec analyze_term_statistics(map()) :: map()
  def analyze_term_statistics(term) do
    content = term.content

    %{
      word_count: count_words(content),
      section_count: count_sections(content),
      paragraph_count: count_paragraphs(content),
      code_block_count: count_code_blocks(content),
      cross_reference_count: length(extract_cross_references(content)),
      keyword_density: calculate_keyword_density(term),
      readability_score: calculate_readability_score(content),
      technical_terms: extract_technical_terms(content),
      complexity_indicators: analyze_complexity_indicators(term, content)
    }
  end

  # Private helper functions

  defp split_frontmatter(content) do
    case String.split(content, ~r/^---\s*$/m, parts: 3) do
      ["", frontmatter, markdown_content] ->
        {:ok, {String.trim(frontmatter), String.trim(markdown_content)}}

      [markdown_content] ->
        # No frontmatter
        {:ok, {"", String.trim(markdown_content)}}

      _ ->
        {:error, "Invalid frontmatter format"}
    end
  end

  defp parse_frontmatter(""), do: {:ok, %{}}

  defp parse_frontmatter(frontmatter_content) do
    case YamlElixir.read_from_string(frontmatter_content) do
      {:ok, parsed} when is_map(parsed) ->
        {:ok, parsed}

      {:ok, _other} ->
        {:error, "Frontmatter must be a YAML map"}

      {:error, reason} ->
        {:error, "YAML parsing error: #{inspect(reason)}"}
    end
  rescue
    e ->
      {:error, "Exception parsing YAML: #{Exception.message(e)}"}
  end

  defp extract_term_id(file_path) do
    file_path
    |> Path.basename()
    |> Path.rootname(".md")
  end

  defp get_file_mtime(file_path) do
    case File.stat(file_path) do
      {:ok, %File.Stat{mtime: mtime}} ->
        mtime
        |> NaiveDateTime.from_erl!()
        |> DateTime.from_naive!("Etc/UTC")

      {:error, _} ->
        DateTime.utc_now()
    end
  end

  defp generate_content_checksum(content) do
    :sha256
    |> :crypto.hash(content)
    |> Base.encode16()
    |> String.downcase()
  end

  # Validation functions

  defp validate_required_fields(term, errors) do
    required_fields = [
      {:title, "Title is required"},
      {:category, "Category is required"},
      {:description, "Description is required"},
      {:domain, "Domain is required"},
      {:complexity, "Complexity level is required"}
    ]

    Enum.reduce(required_fields, errors, fn {field, error_msg}, acc ->
      value = Map.get(term, field)

      if value in [nil, "", []] do
        [error_msg | acc]
      else
        acc
      end
    end)
  end

  defp validate_content_structure(term, errors) do
    content = term.content

    errors =
      if String.length(content) < 500 do
        ["Content is too short (minimum 500 characters)" | errors]
      else
        errors
      end

    errors =
      if count_sections(content) < 3 do
        ["Content should have at least 3 sections" | errors]
      else
        errors
      end

    # Check for required sections
    required_sections = ["## Definition", "## Overview"]

    missing_sections =
      Enum.filter(required_sections, fn section ->
        not String.contains?(content, section)
      end)

    if missing_sections == [] do
      errors
    else
      ["Missing required sections: #{Enum.join(missing_sections, ", ")}" | errors]
    end
  end

  defp validate_cross_references(term, errors) do
    cross_refs = extract_cross_references(term.content)

    # Check for self-references (which are usually errors)
    if term.id in cross_refs do
      ["Term contains self-reference" | errors]
    else
      errors
    end
  end

  defp validate_metadata_consistency(term, errors) do
    # Validate complexity levels
    valid_complexity = ["basic", "intermediate", "advanced", "expert"]

    errors =
      if term.complexity in valid_complexity do
        errors
      else
        ["Invalid complexity level: #{term.complexity}" | errors]
      end

    # Validate category consistency
    valid_categories = [
      "architecture",
      "security",
      "storage",
      "osint",
      "quality",
      "agents",
      "epistemic",
      "infrastructure",
      "framework"
    ]

    errors =
      if term.category in valid_categories do
        errors
      else
        ["Invalid category: #{term.category}" | errors]
      end

    errors
  end

  # Analysis functions

  defp count_words(content) do
    content
    |> String.split(~r/\s+/)
    |> Enum.count(fn word -> String.trim(word) != "" end)
  end

  defp count_sections(content) do
    ~r/^##\s+/m |> Regex.scan(content) |> length()
  end

  defp count_paragraphs(content) do
    content
    |> String.split(~r/\n\s*\n/)
    |> Enum.count(fn para -> String.trim(para) != "" end)
  end

  defp count_code_blocks(content) do
    # Count both fenced code blocks (```) and inline code (`)
    fenced_blocks = ~r/```[\s\S]*?```/ |> Regex.scan(content) |> length()
    inline_code = ~r/`[^`\n]+`/ |> Regex.scan(content) |> length()
    fenced_blocks + inline_code
  end

  defp calculate_keyword_density(term) do
    if term.keywords == [] do
      0.0
    else
      content_words = count_words(term.content)

      keyword_mentions =
        term.keywords
        |> Enum.map(fn keyword ->
          keyword_lower = String.downcase(keyword)
          content_lower = String.downcase(term.content)

          # Count occurrences of each keyword
          (content_lower |> String.split(keyword_lower) |> length()) - 1
        end)
        |> Enum.sum()

      if content_words > 0 do
        keyword_mentions / content_words * 100
      else
        0.0
      end
    end
  end

  defp calculate_readability_score(content) do
    # Simplified readability score based on sentence and word length
    sentences = content |> String.split(~r/[.!?]+/) |> Enum.count(fn s -> String.trim(s) != "" end)
    words = count_words(content)

    if sentences > 0 and words > 0 do
      avg_words_per_sentence = words / sentences

      # Score based on average sentence length (optimal: 15-20 words)
      score =
        cond do
          avg_words_per_sentence < 10 -> 60
          avg_words_per_sentence <= 15 -> 85
          avg_words_per_sentence <= 20 -> 95
          avg_words_per_sentence <= 25 -> 80
          true -> 60
        end

      Float.round(score, 1)
    else
      0.0
    end
  end

  defp extract_technical_terms(content) do
    # Pattern to find technical terms (CamelCase, acronyms, code terms)
    technical_patterns = [
      # CamelCase
      ~r/\b[A-Z][a-z]+[A-Z][a-zA-Z]*\b/,
      # Acronyms
      ~r/\b[A-Z]{2,}\b/,
      # Code terms in backticks
      ~r/`[^`]+`/,
      # Function calls
      ~r/\b\w+\.\w+\(\)/
    ]

    technical_patterns
    |> Enum.flat_map(fn pattern ->
      pattern
      |> Regex.scan(content, capture: :all)
      |> List.flatten()
    end)
    |> Enum.uniq()
    # Limit to top 20 technical terms
    |> Enum.take(20)
  end

  defp analyze_complexity_indicators(_term, content) do
    %{
      has_code_examples: String.contains?(content, "```"),
      has_elixir_code: String.contains?(content, "```elixir"),
      mentions_otp: String.contains?(String.downcase(content), "otp"),
      mentions_genserver: String.contains?(String.downcase(content), "genserver"),
      cross_reference_ratio: length(extract_cross_references(content)) / max(1, count_words(content)) * 1000,
      section_depth: calculate_max_heading_depth(content),
      technical_term_density: length(extract_technical_terms(content)) / max(1, count_words(content)) * 100
    }
  end

  defp calculate_max_heading_depth(content) do
    headings = Regex.scan(~r/^(\#{1,6})\s+/m, content, capture: :all_but_first)

    if headings == [] do
      0
    else
      headings
      |> List.flatten()
      |> Enum.map(&String.length/1)
      |> Enum.max()
    end
  end

  defp calculate_quality_score(term) do
    # Multi-factor quality score calculation
    content_score = min(100, String.length(term.content) / 1500 * 100)
    structure_score = min(100, count_sections(term.content) / 8 * 100)
    cross_ref_score = min(100, length(extract_cross_references(term.content)) / 3 * 100)
    metadata_score = calculate_metadata_completeness_score(term)

    # Weighted average
    weights = %{content: 0.3, structure: 0.2, cross_refs: 0.2, metadata: 0.3}

    score =
      content_score * weights.content +
        structure_score * weights.structure +
        cross_ref_score * weights.cross_refs +
        metadata_score * weights.metadata

    Float.round(score, 1)
  end

  defp calculate_metadata_completeness_score(term) do
    optional_fields = [
      :abbreviation,
      :related_terms,
      :related_apps,
      :elixir_module,
      :date_created,
      :date_updated,
      :version,
      :keywords
    ]

    present_optional_fields =
      Enum.count(optional_fields, fn field ->
        value = Map.get(term, field)
        value not in [nil, "", []]
      end)

    present_optional_fields / length(optional_fields) * 100
  end

  defp generate_recommendations(term) do
    recommendations = []

    recommendations =
      if String.length(term.content) < 1500 do
        ["Consider expanding the content to provide more comprehensive coverage" | recommendations]
      else
        recommendations
      end

    recommendations =
      if count_sections(term.content) < 5 do
        ["Add more sections to improve content structure (examples, best practices, etc.)" | recommendations]
      else
        recommendations
      end

    recommendations =
      if length(extract_cross_references(term.content)) < 3 do
        ["Add more cross-references to related terms to improve navigation" | recommendations]
      else
        recommendations
      end

    recommendations =
      if term.keywords == [] do
        ["Add keywords to improve searchability" | recommendations]
      else
        recommendations
      end

    recommendations =
      if not String.contains?(term.content, "```") and term.beam_related do
        ["Consider adding code examples for this technical term" | recommendations]
      else
        recommendations
      end

    Enum.reverse(recommendations)
  end
end
