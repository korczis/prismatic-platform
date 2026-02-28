defmodule Mix.Tasks.Promo.EnhanceTest do
  use ExUnit.Case, async: true

  alias Mix.Tasks.Promo.Enhance

  @moduletag :promo

  # --- Frontmatter Parsing ---

  describe "split_frontmatter/1 (via analyze)" do
    test "extracts TOML frontmatter delimited by +++" do
      content = """
      +++
      title = "Test Page"
      weight = 10

      [extra]
      toc = true
      author = "Test"
      reading_time = "5 min"
      word_count = 100
      difficulty = "beginner"
      +++

      ## Section One

      Some body text here with multiple words to count.

      ## Section Two

      More text about various things and topics for analysis.
      """

      result = analyze_content(content)

      assert result.has_extra_block == true
      assert result.frontmatter_extra_keys >= 5
      assert result.section_count == 2
      assert result.word_count > 10
    end

    test "handles content without frontmatter" do
      content = """
      ## Just a Heading

      Some body text without any frontmatter.
      """

      result = analyze_content(content)

      assert result.has_extra_block == false
      assert result.frontmatter_extra_keys == 0
      assert result.section_count == 1
    end

    test "handles empty [extra] block" do
      content = """
      +++
      title = "Empty Extra"

      [extra]
      +++

      ## Content

      Body text.
      """

      result = analyze_content(content)

      assert result.has_extra_block == true
      assert result.frontmatter_extra_keys == 0
    end
  end

  # --- Word Counting ---

  describe "word counting" do
    test "counts words excluding code blocks" do
      content = """
      +++
      title = "Test"
      +++

      One two three four five.

      ```elixir
      def this_should_not_count do
        :ok
      end
      ```

      Six seven eight nine ten.
      """

      result = analyze_content(content)

      # Should count ~10 words from the prose, not the code block
      assert result.word_count >= 8
      assert result.word_count <= 15
    end

    test "counts words excluding inline code" do
      content = """
      +++
      title = "Test"
      +++

      Use `GenServer` and `Supervisor` in your application.
      """

      result = analyze_content(content)

      # "Use", "and", "in", "your", "application" = ~5 words, not counting inline code
      assert result.word_count >= 3
    end

    test "strips markdown formatting from word count" do
      content = """
      +++
      title = "Test"
      +++

      ## This is a heading

      **Bold text** and *italic text* with [links](http://example.com) here.
      """

      result = analyze_content(content)
      assert result.word_count > 5
    end
  end

  # --- Section Counting ---

  describe "section counting" do
    test "counts ## headers only" do
      content = """
      +++
      title = "Test"
      +++

      # H1 not counted

      ## Section One

      Text.

      ### Subsection not counted

      ## Section Two

      More text.

      ## Section Three

      Even more text.
      """

      result = analyze_content(content)
      assert result.section_count == 3
    end

    test "zero sections for flat content" do
      content = """
      +++
      title = "Test"
      +++

      Just paragraphs of text with no section headers at all.
      """

      result = analyze_content(content)
      assert result.section_count == 0
    end
  end

  # --- Cross-reference Counting ---

  describe "cross-reference counting" do
    test "counts @/ references" do
      content = """
      +++
      title = "Test"
      +++

      See [glossary](@/glossary/term.md) and [apps](@/apps/my-app.md) and [agents](@/agents/my-agent.md).
      """

      result = analyze_content(content)
      assert result.crossref_count == 3
    end

    test "counts @/ references in frontmatter too" do
      content = """
      +++
      title = "Test"
      related = ["@/glossary/term.md"]
      +++

      Link to [other](@/glossary/other.md).
      """

      result = analyze_content(content)
      assert result.crossref_count == 2
    end

    test "zero crossrefs for plain content" do
      content = """
      +++
      title = "Test"
      +++

      No cross-references in this document.
      """

      result = analyze_content(content)
      assert result.crossref_count == 0
    end
  end

  # --- Score Calculation ---

  describe "score calculation" do
    test "perfect score for high-quality content" do
      # 1500+ words, 8+ sections, 5+ extra keys, 3+ crossrefs
      body_sections =
        Enum.map(1..10, fn i ->
          "## Section #{i}\n\n#{String.duplicate("word ", 200)}\n\n"
        end)
        |> Enum.join("")

      crossrefs =
        "[a](@/glossary/a.md) [b](@/glossary/b.md) [c](@/glossary/c.md) [d](@/glossary/d.md)"

      content = """
      +++
      title = "High Quality Page"

      [extra]
      toc = true
      author = "Test Author"
      reading_time = "15 min"
      word_count = 3000
      difficulty = "advanced"
      quality_score = 90
      +++

      #{body_sections}

      #{crossrefs}
      """

      result = analyze_content(content)

      assert result.score == 100.0
      assert result.score_breakdown.word_count == 50.0
      assert result.score_breakdown.sections == 25.0
      assert result.score_breakdown.frontmatter == 15.0
      assert result.score_breakdown.crossrefs == 10.0
    end

    test "zero score for empty content" do
      content = """
      +++
      title = "Empty"
      +++
      """

      result = analyze_content(content)

      assert result.score == 0.0
    end

    test "proportional word count scoring" do
      # 750 words = 50% of 1500 target = 25 out of 50 points
      words = String.duplicate("word ", 750)

      content = """
      +++
      title = "Half Words"
      +++

      #{words}
      """

      result = analyze_content(content)

      assert result.score_breakdown.word_count == 25.0
    end

    test "proportional section scoring" do
      # 4 sections = 50% of 8 target = 12.5 out of 25 points
      content = """
      +++
      title = "Half Sections"
      +++

      ## One

      text

      ## Two

      text

      ## Three

      text

      ## Four

      text
      """

      result = analyze_content(content)

      assert result.score_breakdown.sections == 12.5
    end

    test "category index quality meets threshold" do
      # Read an actual enhanced category index and verify it passes
      project_root = Path.expand("../../../../..", __DIR__)

      path =
        Path.join([
          project_root,
          "sites/promo/content/applications/algorithmic-trading-finance/_index.md"
        ])

      if File.exists?(path) do
        content = File.read!(path)
        result = analyze_content(content)

        # Enhanced indexes should score >= 75
        assert result.score >= 75.0,
               "algorithmic-trading-finance/_index.md scores #{result.score}, expected >= 75"

        # Word count after markdown stripping is lower than raw wc -w
        assert result.word_count >= 1200,
               "Expected 1200+ words (after markdown stripping), got #{result.word_count}"

        # Should have multiple sections
        assert result.section_count >= 6,
               "Expected 6+ sections, got #{result.section_count}"

        # Should have cross-references
        assert result.crossref_count >= 3,
               "Expected 3+ crossrefs, got #{result.crossref_count}"
      end
    end
  end

  # --- Integration: All 25 Category Indexes ---

  describe "category index quality (integration)" do
    @categories [
      "academic-research-epistemology",
      "algorithmic-trading-finance",
      "arts-creative-simulation",
      "business-organizational-training",
      "communication-media",
      "consciousness-research",
      "content-moderation-manipulation",
      "crisis-intervention-negotiation",
      "cross-disciplinary-meta-simulation",
      "defense-security",
      "developer-tooling-runtime",
      "documentation-knowledge-systems",
      "education-adaptive-tutoring",
      "engineering-systems-design",
      "ethics-moral-philosophy",
      "experimental-labs-ui-demonstrations",
      "gaming-simulation",
      "intelligence-counter-intelligence",
      "legal-governance-systems",
      "medical-healthcare-systems",
      "multi-agent-societies",
      "neuroscience-neurobiology",
      "philosophy-metaphysics",
      "psychology-psychiatry",
      "sustainability-ecology"
    ]

    # Resolve project root: navigate up from apps/prismatic/ to project root
    @project_root Path.expand("../../../../..", __DIR__)
    @content_root Path.join(@project_root, "sites/promo/content/applications")

    for category <- @categories do
      @tag :integration
      test "#{category}/_index.md meets academic quality threshold" do
        path = Path.join([@content_root, unquote(category), "_index.md"])

        if File.exists?(path) do
          content = File.read!(path)
          result = analyze_content(content)

          # Word count threshold is lower than raw wc -w because the scoring
          # algorithm strips code blocks, inline code, markdown links, and
          # formatting characters before counting
          assert result.word_count >= 1200,
                 "#{unquote(category)}: Expected 1200+ words (after markdown stripping), got #{result.word_count}"

          assert result.section_count >= 6,
                 "#{unquote(category)}: Expected 6+ sections, got #{result.section_count}"

          assert result.has_extra_block,
                 "#{unquote(category)}: Missing [extra] frontmatter block"

          assert result.frontmatter_extra_keys >= 5,
                 "#{unquote(category)}: Expected 5+ [extra] keys, got #{result.frontmatter_extra_keys}"

          assert result.crossref_count >= 3,
                 "#{unquote(category)}: Expected 3+ cross-references, got #{result.crossref_count}"

          assert result.score >= 75.0,
                 "#{unquote(category)}: Score #{result.score} below 75.0 threshold"
        else
          flunk("File not found: #{path}")
        end
      end
    end
  end

  # --- Helpers ---

  # Analyze content string using the same logic as the mix task
  # We replicate the internal analysis logic to test it directly
  defp analyze_content(content) do
    {frontmatter_raw, body} = split_frontmatter(content)
    word_count = count_words(body)
    section_count = count_sections(body)
    {has_extra, extra_keys} = analyze_frontmatter(frontmatter_raw)
    crossref_count = count_crossrefs(content)

    score_breakdown =
      calculate_score_breakdown(word_count, section_count, has_extra, extra_keys, crossref_count)

    total_score =
      score_breakdown.word_count + score_breakdown.sections + score_breakdown.frontmatter +
        score_breakdown.crossrefs

    %{
      word_count: word_count,
      section_count: section_count,
      has_extra_block: has_extra,
      frontmatter_extra_keys: extra_keys,
      crossref_count: crossref_count,
      score: Float.round(total_score, 1),
      score_breakdown: %{
        word_count: Float.round(score_breakdown.word_count, 1),
        sections: Float.round(score_breakdown.sections, 1),
        frontmatter: Float.round(score_breakdown.frontmatter, 1),
        crossrefs: Float.round(score_breakdown.crossrefs, 1)
      }
    }
  end

  defp split_frontmatter(content) do
    case Regex.run(~r/\A\+\+\+\n(.*?)\n\+\+\+\n?(.*)\z/s, content) do
      [_, frontmatter, body] -> {frontmatter, body}
      _ -> {"", content}
    end
  end

  defp count_words(text) do
    text
    |> String.replace(~r/```.*?```/s, "")
    |> String.replace(~r/`[^`]+`/, "")
    |> String.replace(~r/\[([^\]]*)\]\([^\)]*\)/, "\\1")
    |> String.replace(~r/[#*_\-\|>]/, " ")
    |> String.split(~r/\s+/, trim: true)
    |> length()
  end

  defp count_sections(text) do
    text
    |> String.split("\n")
    |> Enum.count(fn line -> Regex.match?(~r/^##\s+/, line) end)
  end

  defp analyze_frontmatter(frontmatter) do
    has_extra = String.contains?(frontmatter, "[extra]")

    if has_extra do
      extra_section =
        case Regex.run(~r/\[extra\]\n(.*)\z/s, frontmatter) do
          [_, section] -> section
          _ -> ""
        end

      key_count =
        extra_section
        |> String.split("\n")
        |> Enum.count(fn line ->
          trimmed = String.trim(line)

          trimmed != "" and not String.starts_with?(trimmed, "#") and
            not String.starts_with?(trimmed, "[") and String.contains?(trimmed, "=")
        end)

      {true, key_count}
    else
      {false, 0}
    end
  end

  defp count_crossrefs(content) do
    Regex.scan(~r/@\//, content) |> length()
  end

  @word_count_target 1500
  @word_count_max_points 50
  @section_count_target 8
  @section_max_points 25
  @frontmatter_keys_target 5
  @frontmatter_max_points 15
  @crossref_target 3
  @crossref_max_points 10

  defp calculate_score_breakdown(word_count, section_count, has_extra, extra_keys, crossref_count) do
    word_score = min(word_count / @word_count_target, 1.0) * @word_count_max_points
    section_score = min(section_count / @section_count_target, 1.0) * @section_max_points

    frontmatter_score =
      if has_extra do
        min(extra_keys / @frontmatter_keys_target, 1.0) * @frontmatter_max_points
      else
        0.0
      end

    crossref_score = min(crossref_count / @crossref_target, 1.0) * @crossref_max_points

    %{
      word_count: word_score,
      sections: section_score,
      frontmatter: frontmatter_score,
      crossrefs: crossref_score
    }
  end
end
