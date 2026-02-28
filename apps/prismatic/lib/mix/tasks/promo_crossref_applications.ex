defmodule Mix.Tasks.Promo.CrossrefApplications do
  @moduledoc """
  Adds cross-references to all application articles in the promo site.

  For each of the 626 application articles, this task:
  1. Finds 3-5 related articles in OTHER categories (via title word overlap + category affinity)
  2. Converts glossary_terms from frontmatter into inline `@/glossary/term.md` links (first occurrence)
  3. Adds a "Related Applications" section with links to related articles
  4. Adds a "Further Reading" section with links to category index + related categories

  The task is idempotent — re-running it replaces existing cross-reference sections.

  ## Usage

      mix promo.crossref_applications                    # Process all articles
      mix promo.crossref_applications --category defense-security  # Single category
      mix promo.crossref_applications --dry-run           # Preview without writing
      mix promo.crossref_applications --verbose           # Show detailed output
  """

  use Mix.Task

  @shortdoc "Add cross-references to application articles"

  @project_root Path.expand("../../../../..", __DIR__)
  @content_root Path.join(@project_root, "sites/promo/content")
  @applications_root Path.join(@content_root, "applications")
  @glossary_root Path.join(@content_root, "glossary")

  # Category affinity matrix — categories that are semantically related
  @category_affinities %{
    "academic-research-epistemology" => [
      "philosophy-metaphysics",
      "education-adaptive-tutoring",
      "documentation-knowledge-systems",
      "consciousness-research",
      "cross-disciplinary-meta-simulation"
    ],
    "algorithmic-trading-finance" => [
      "business-organizational-training",
      "legal-governance-systems",
      "ethics-moral-philosophy",
      "engineering-systems-design",
      "multi-agent-societies"
    ],
    "arts-creative-simulation" => [
      "gaming-simulation",
      "education-adaptive-tutoring",
      "consciousness-research",
      "psychology-psychiatry",
      "experimental-labs-ui-demonstrations"
    ],
    "business-organizational-training" => [
      "algorithmic-trading-finance",
      "legal-governance-systems",
      "crisis-intervention-negotiation",
      "communication-media",
      "multi-agent-societies"
    ],
    "communication-media" => [
      "content-moderation-manipulation",
      "psychology-psychiatry",
      "education-adaptive-tutoring",
      "business-organizational-training",
      "crisis-intervention-negotiation"
    ],
    "consciousness-research" => [
      "philosophy-metaphysics",
      "neuroscience-neurobiology",
      "psychology-psychiatry",
      "academic-research-epistemology",
      "cross-disciplinary-meta-simulation"
    ],
    "content-moderation-manipulation" => [
      "communication-media",
      "intelligence-counter-intelligence",
      "ethics-moral-philosophy",
      "defense-security",
      "legal-governance-systems"
    ],
    "crisis-intervention-negotiation" => [
      "defense-security",
      "psychology-psychiatry",
      "medical-healthcare-systems",
      "communication-media",
      "business-organizational-training"
    ],
    "cross-disciplinary-meta-simulation" => [
      "multi-agent-societies",
      "academic-research-epistemology",
      "consciousness-research",
      "philosophy-metaphysics",
      "engineering-systems-design"
    ],
    "defense-security" => [
      "intelligence-counter-intelligence",
      "crisis-intervention-negotiation",
      "content-moderation-manipulation",
      "engineering-systems-design",
      "legal-governance-systems"
    ],
    "developer-tooling-runtime" => [
      "engineering-systems-design",
      "documentation-knowledge-systems",
      "experimental-labs-ui-demonstrations",
      "education-adaptive-tutoring",
      "multi-agent-societies"
    ],
    "documentation-knowledge-systems" => [
      "developer-tooling-runtime",
      "education-adaptive-tutoring",
      "academic-research-epistemology",
      "communication-media",
      "engineering-systems-design"
    ],
    "education-adaptive-tutoring" => [
      "psychology-psychiatry",
      "academic-research-epistemology",
      "gaming-simulation",
      "communication-media",
      "documentation-knowledge-systems"
    ],
    "engineering-systems-design" => [
      "developer-tooling-runtime",
      "defense-security",
      "algorithmic-trading-finance",
      "sustainability-ecology",
      "medical-healthcare-systems"
    ],
    "ethics-moral-philosophy" => [
      "philosophy-metaphysics",
      "legal-governance-systems",
      "consciousness-research",
      "content-moderation-manipulation",
      "academic-research-epistemology"
    ],
    "experimental-labs-ui-demonstrations" => [
      "developer-tooling-runtime",
      "gaming-simulation",
      "arts-creative-simulation",
      "education-adaptive-tutoring",
      "engineering-systems-design"
    ],
    "gaming-simulation" => [
      "arts-creative-simulation",
      "education-adaptive-tutoring",
      "multi-agent-societies",
      "psychology-psychiatry",
      "experimental-labs-ui-demonstrations"
    ],
    "intelligence-counter-intelligence" => [
      "defense-security",
      "content-moderation-manipulation",
      "crisis-intervention-negotiation",
      "legal-governance-systems",
      "communication-media"
    ],
    "legal-governance-systems" => [
      "ethics-moral-philosophy",
      "business-organizational-training",
      "algorithmic-trading-finance",
      "content-moderation-manipulation",
      "intelligence-counter-intelligence"
    ],
    "medical-healthcare-systems" => [
      "psychology-psychiatry",
      "neuroscience-neurobiology",
      "crisis-intervention-negotiation",
      "ethics-moral-philosophy",
      "engineering-systems-design"
    ],
    "multi-agent-societies" => [
      "cross-disciplinary-meta-simulation",
      "gaming-simulation",
      "business-organizational-training",
      "algorithmic-trading-finance",
      "consciousness-research"
    ],
    "neuroscience-neurobiology" => [
      "consciousness-research",
      "psychology-psychiatry",
      "medical-healthcare-systems",
      "philosophy-metaphysics",
      "education-adaptive-tutoring"
    ],
    "philosophy-metaphysics" => [
      "consciousness-research",
      "ethics-moral-philosophy",
      "academic-research-epistemology",
      "neuroscience-neurobiology",
      "cross-disciplinary-meta-simulation"
    ],
    "psychology-psychiatry" => [
      "neuroscience-neurobiology",
      "consciousness-research",
      "medical-healthcare-systems",
      "education-adaptive-tutoring",
      "crisis-intervention-negotiation"
    ],
    "sustainability-ecology" => [
      "engineering-systems-design",
      "ethics-moral-philosophy",
      "legal-governance-systems",
      "multi-agent-societies",
      "cross-disciplinary-meta-simulation"
    ]
  }

  # Words to ignore when computing title similarity
  @stop_words MapSet.new(~w[
    the a an in on of for to and or with by from as at is are was were
    be been being has have had do does did will would shall should may
    might can could must that this these those it its they them their
    we our us you your he she him her which what where when who whom
    how why all each every both few many much more most some any no not
    very also just only than too so up out about after into over under
    between through during before above below again further then once
    agent based system simulation model analysis platform via using
  ])

  @impl Mix.Task
  def run(args) do
    {opts, _rest, _invalid} =
      OptionParser.parse(args,
        strict: [
          category: :string,
          dry_run: :boolean,
          verbose: :boolean
        ]
      )

    dry_run = Keyword.get(opts, :dry_run, false)
    verbose = Keyword.get(opts, :verbose, false)
    category_filter = Keyword.get(opts, :category)

    Mix.shell().info("Building article index...")
    article_index = build_article_index()

    Mix.shell().info(
      "  #{map_size(article_index)} articles indexed across #{length(list_categories())} categories"
    )

    glossary_slugs = build_glossary_index()
    Mix.shell().info("  #{MapSet.size(glossary_slugs)} glossary terms available")

    categories =
      if category_filter do
        [category_filter]
      else
        list_categories()
      end

    stats = %{processed: 0, crossrefs_added: 0, glossary_links_added: 0, skipped: 0}

    stats =
      Enum.reduce(categories, stats, fn category, acc ->
        process_category(category, article_index, glossary_slugs, dry_run, verbose, acc)
      end)

    Mix.shell().info("")
    Mix.shell().info("=== Cross-Reference Summary ===")
    Mix.shell().info("  Articles processed: #{stats.processed}")
    Mix.shell().info("  Cross-references added: #{stats.crossrefs_added}")
    Mix.shell().info("  Glossary links added: #{stats.glossary_links_added}")
    Mix.shell().info("  Skipped (already had): #{stats.skipped}")

    if dry_run do
      Mix.shell().info("  [DRY RUN] No files were modified")
    end
  end

  defp process_category(category, article_index, glossary_slugs, dry_run, verbose, stats) do
    articles = list_articles(category)

    if verbose do
      Mix.shell().info("\n--- #{category} (#{length(articles)} articles) ---")
    end

    Enum.reduce(articles, stats, fn path, acc ->
      process_article(path, category, article_index, glossary_slugs, dry_run, verbose, acc)
    end)
  end

  defp process_article(path, category, article_index, glossary_slugs, dry_run, verbose, stats) do
    content = File.read!(path)
    slug = Path.basename(path, ".md")

    # Parse frontmatter and body
    {frontmatter, body} = split_frontmatter(content)

    # Extract glossary_terms from frontmatter
    article_glossary_terms = extract_glossary_terms(frontmatter)

    # Find related articles from OTHER categories
    related = find_related_articles(slug, category, article_index)

    # Find valid glossary terms that exist as files
    valid_glossary = filter_valid_glossary_terms(article_glossary_terms, glossary_slugs)

    # Check if article already has cross-reference sections
    has_related_section = String.contains?(body, "## Related Applications")
    has_further_reading = String.contains?(body, "## Further Reading")

    # Strip existing cross-reference sections (idempotent)
    body = strip_existing_crossref_sections(body)

    # Add glossary links to body (first occurrence of each term)
    {body, glossary_count} = inject_glossary_links(body, valid_glossary)

    # Build cross-reference sections
    related_section = build_related_section(related)
    further_reading_section = build_further_reading_section(category)

    # Inject sections before "Connect & Contribute"
    body = inject_crossref_sections(body, related_section, further_reading_section)

    # Reconstruct full content
    new_content = reconstruct_content(frontmatter, body)

    # Update crossref_count in frontmatter if possible
    crossref_count = count_crossrefs(new_content)

    if verbose do
      Mix.shell().info(
        "  #{slug}: +#{length(related)} related, +#{glossary_count} glossary, #{crossref_count} total @/ refs"
      )
    end

    # Write file
    unless dry_run do
      File.write!(path, new_content)
    end

    %{
      stats
      | processed: stats.processed + 1,
        crossrefs_added: stats.crossrefs_added + length(related),
        glossary_links_added: stats.glossary_links_added + glossary_count,
        skipped:
          if(has_related_section and has_further_reading,
            do: stats.skipped + 1,
            else: stats.skipped
          )
    }
  end

  # --- Index Building ---

  defp build_article_index do
    list_categories()
    |> Enum.flat_map(fn category ->
      list_articles(category)
      |> Enum.map(fn path ->
        slug = Path.basename(path, ".md")
        content = File.read!(path)
        {frontmatter, _body} = split_frontmatter(content)
        title = extract_title(frontmatter, slug)
        keywords = extract_title_keywords(title) ++ extract_slug_keywords(slug)

        {slug,
         %{
           category: category,
           slug: slug,
           title: title,
           keywords: MapSet.new(keywords),
           path: "applications/#{category}/#{slug}.md"
         }}
      end)
    end)
    |> Map.new()
  end

  defp build_glossary_index do
    Path.join(@glossary_root, "*.md")
    |> Path.wildcard()
    |> Enum.map(fn path -> Path.basename(path, ".md") end)
    |> Enum.reject(&(&1 == "_index"))
    |> MapSet.new()
  end

  defp list_categories do
    Path.join(@applications_root, "*")
    |> Path.wildcard()
    |> Enum.filter(&File.dir?/1)
    |> Enum.map(&Path.basename/1)
    |> Enum.sort()
  end

  defp list_articles(category) do
    Path.join([@applications_root, category, "*.md"])
    |> Path.wildcard()
    |> Enum.reject(fn path -> Path.basename(path) == "_index.md" end)
    |> Enum.sort()
  end

  # --- Related Article Discovery ---

  defp find_related_articles(slug, source_category, article_index) do
    source_keywords =
      case Map.get(article_index, slug) do
        nil -> MapSet.new(extract_slug_keywords(slug))
        info -> info.keywords
      end

    # Get affine categories (preferred targets for cross-references)
    affine_categories = Map.get(@category_affinities, source_category, [])

    article_index
    |> Enum.reject(fn {_key, info} -> info.category == source_category end)
    |> Enum.map(fn {_key, info} ->
      # Compute keyword overlap score
      overlap = MapSet.intersection(source_keywords, info.keywords) |> MapSet.size()

      # Boost score for articles in affine categories
      affinity_boost = if info.category in affine_categories, do: 2, else: 0

      # Prefer diverse categories
      {info, overlap + affinity_boost}
    end)
    |> Enum.filter(fn {_info, score} -> score > 0 end)
    |> Enum.sort_by(fn {_info, score} -> score end, :desc)
    |> ensure_category_diversity(4)
    |> Enum.take(4)
    |> Enum.map(fn {info, _score} -> info end)
  end

  # Ensure we pick from diverse categories (max 2 per category)
  defp ensure_category_diversity(scored_articles, target_count) do
    {selected, _seen} =
      Enum.reduce(scored_articles, {[], %{}}, fn {info, _score} = entry, {acc, category_counts} ->
        count = Map.get(category_counts, info.category, 0)

        if length(acc) < target_count * 2 and count < 2 do
          {acc ++ [entry], Map.put(category_counts, info.category, count + 1)}
        else
          {acc, category_counts}
        end
      end)

    selected
  end

  # --- Glossary Link Injection ---

  defp extract_glossary_terms(frontmatter) do
    case Regex.run(~r/glossary_terms\s*=\s*\[([^\]]*)\]/, frontmatter) do
      [_, terms_str] ->
        Regex.scan(~r/"([^"]+)"/, terms_str)
        |> Enum.map(fn [_, term] -> term end)

      _ ->
        []
    end
  end

  defp filter_valid_glossary_terms(terms, glossary_slugs) do
    terms
    |> Enum.filter(fn term ->
      slug = term_to_slug(term)
      MapSet.member?(glossary_slugs, slug)
    end)
  end

  defp inject_glossary_links(body, []), do: {body, 0}

  defp inject_glossary_links(body, glossary_terms) do
    # Sort by length descending to match longer terms first
    sorted_terms = Enum.sort_by(glossary_terms, &String.length/1, :desc)

    {new_body, count} =
      Enum.reduce(sorted_terms, {body, 0}, fn term, {text, cnt} ->
        slug = term_to_slug(term)
        link = "[#{term}](@/glossary/#{slug}.md)"

        # Match first occurrence of the term in body text (not in code blocks, not already linked)
        # Case-insensitive match for the term, but only outside of:
        # - Code blocks (``` ... ```)
        # - Inline code (` ... `)
        # - Existing markdown links [...](...) or @/... patterns
        case replace_first_occurrence(text, term, link) do
          {:replaced, new_text} -> {new_text, cnt + 1}
          :not_found -> {text, cnt}
        end
      end)

    {new_body, count}
  end

  defp replace_first_occurrence(text, term, link) do
    # Split by code blocks first to avoid replacing inside them
    parts = String.split(text, ~r/```.*?```/s)

    if length(parts) <= 1 do
      # No code blocks — simple replacement
      replace_in_prose(text, term, link)
    else
      # Interleave prose parts and code blocks, only replace in prose
      code_blocks = Regex.scan(~r/```.*?```/s, text) |> Enum.map(fn [block] -> block end)
      replace_in_parts(parts, code_blocks, term, link)
    end
  end

  defp replace_in_prose(text, term, _link) do
    slug = term_to_slug(term)

    # Pattern: match term as a whole word, not inside existing links or inline code
    pattern =
      ~r/(?<![`\[\/])(?<!\w)(#{Regex.escape(term)})(?!\w)(?![`\]\(])/i

    if Regex.match?(pattern, text) do
      # Replace first occurrence, preserving the original casing from the text
      new_text =
        Regex.replace(
          pattern,
          text,
          fn _, matched_text ->
            "[#{matched_text}](@/glossary/#{slug}.md)"
          end,
          global: false
        )

      {:replaced, new_text}
    else
      :not_found
    end
  end

  defp replace_in_parts(prose_parts, code_blocks, term, link) do
    {new_parts, replaced} =
      Enum.reduce(prose_parts, {[], false}, fn part, {acc, already_replaced} ->
        if already_replaced do
          {acc ++ [part], true}
        else
          case replace_in_prose(part, term, link) do
            {:replaced, new_part} -> {acc ++ [new_part], true}
            :not_found -> {acc ++ [part], false}
          end
        end
      end)

    if replaced do
      # Reconstruct text by interleaving prose and code blocks
      result = interleave(new_parts, code_blocks)
      {:replaced, result}
    else
      :not_found
    end
  end

  defp interleave(prose_parts, code_blocks) do
    interleave_acc(prose_parts, code_blocks, [])
  end

  defp interleave_acc([p], _codes, acc), do: Enum.join(Enum.reverse([p | acc]))

  defp interleave_acc([p | rest_prose], [c | rest_codes], acc) do
    interleave_acc(rest_prose, rest_codes, [c, p | acc])
  end

  defp interleave_acc([], _codes, acc), do: Enum.join(Enum.reverse(acc))

  # --- Section Building ---

  defp build_related_section([]), do: nil

  defp build_related_section(related_articles) do
    links =
      Enum.map_join(related_articles, "\n", fn info ->
        category_label = humanize_category(info.category)
        "- [#{info.title}](@/#{info.path}) — *#{category_label}*"
      end)

    """

    ---

    ## Related Applications

    Explore related applications across the Prismatic Platform ecosystem:

    #{links}
    """
  end

  defp build_further_reading_section(category) do
    category_label = humanize_category(category)
    affine = Map.get(@category_affinities, category, []) |> Enum.take(3)

    affine_links =
      Enum.map_join(affine, "\n", fn cat ->
        label = humanize_category(cat)
        "- [#{label}](@/applications/#{cat}/_index.md)"
      end)

    """

    ## Further Reading

    - [#{category_label} — All Applications](@/applications/#{category}/_index.md)
    #{affine_links}
    - [Prismatic Application Catalogue](@/applications/_index.md)
    """
  end

  # --- Content Manipulation ---

  defp strip_existing_crossref_sections(body) do
    body
    |> strip_section("## Related Applications")
    |> strip_section("## Further Reading")
  end

  defp strip_section(text, section_heading) do
    # Remove section from heading to next ## heading or "---" separator or "## Connect"
    pattern =
      ~r/\n---\n\n#{Regex.escape(section_heading)}.*?(?=\n---\n|\n## Connect & Contribute|\z)/s

    result = Regex.replace(pattern, text, "")

    # Also try without leading ---
    pattern2 = ~r/\n#{Regex.escape(section_heading)}.*?(?=\n---\n|\n## Connect & Contribute|\z)/s
    Regex.replace(pattern2, result, "")
  end

  defp inject_crossref_sections(body, related_section, further_reading_section) do
    # Insert before "## Connect & Contribute" if it exists
    if String.contains?(body, "## Connect & Contribute") do
      [before, connect_section] = String.split(body, "## Connect & Contribute", parts: 2)

      before =
        before
        |> String.trim_trailing()

      sections =
        [related_section, further_reading_section]
        |> Enum.reject(&is_nil/1)
        |> Enum.join("\n")

      result = "#{before}\n#{sections}\n\n---\n\n## Connect & Contribute#{connect_section}"

      # Deduplicate consecutive --- separators
      Regex.replace(~r/(\n---\n){2,}/, result, "\n---\n")
    else
      # Append at end
      sections =
        [related_section, further_reading_section]
        |> Enum.reject(&is_nil/1)
        |> Enum.join("\n")

      "#{String.trim_trailing(body)}\n#{sections}\n"
    end
  end

  # --- Frontmatter Helpers ---

  defp split_frontmatter(content) do
    case Regex.run(~r/\A\+\+\+\n(.*?)\n\+\+\+\n?(.*)\z/s, content) do
      [_, frontmatter, body] -> {frontmatter, body}
      _ -> {"", content}
    end
  end

  defp reconstruct_content(frontmatter, body) do
    if frontmatter == "" do
      body
    else
      "+++\n#{frontmatter}\n+++\n#{body}"
    end
  end

  defp extract_title(frontmatter, fallback_slug) do
    case Regex.run(~r/title\s*=\s*"([^"]*)"/, frontmatter) do
      [_, title] -> title
      _ -> humanize_slug(fallback_slug)
    end
  end

  # --- Keyword Extraction ---

  defp extract_title_keywords(title) do
    title
    |> String.downcase()
    |> String.replace(~r/[^a-z0-9\s-]/, "")
    |> String.split(~r/[\s-]+/, trim: true)
    |> Enum.reject(&MapSet.member?(@stop_words, &1))
    |> Enum.reject(&(String.length(&1) < 3))
  end

  defp extract_slug_keywords(slug) do
    slug
    |> String.split("-")
    |> Enum.reject(&MapSet.member?(@stop_words, &1))
    |> Enum.reject(&(String.length(&1) < 3))
  end

  # --- Utility ---

  defp term_to_slug(term) do
    term
    |> String.downcase()
    |> String.replace(~r/[^a-z0-9]+/, "-")
    |> String.trim("-")
  end

  defp humanize_category(category) do
    category
    |> String.split("-")
    |> Enum.map_join(" ", &String.capitalize/1)
  end

  defp humanize_slug(slug) do
    slug
    |> String.split("-")
    |> Enum.map_join(" ", &String.capitalize/1)
  end

  defp count_crossrefs(content) do
    Regex.scan(~r/@\//, content) |> length()
  end
end
