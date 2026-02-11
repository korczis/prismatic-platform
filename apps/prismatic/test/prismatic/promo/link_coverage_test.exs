defmodule Prismatic.Promo.LinkCoverageTest do
  @moduledoc """
  Comprehensive test suite verifying 100% internal link integrity, route coverage,
  frontmatter validity, and content quality for the Prismatic promo site.

  Scans all markdown files in `sites/promo/content/` recursively, extracts every
  `@/` internal link (Zola format) and relative URL link, then verifies each target
  resolves to an existing content file. Reports broken links with source file, line
  number, and target path.
  """

  use ExUnit.Case, async: true

  @promo_content_dir Path.expand(
                       Path.join([
                         __DIR__,
                         "..",
                         "..",
                         "..",
                         "..",
                         "..",
                         "sites",
                         "promo",
                         "content"
                       ])
                     )

  @expected_sections ~w(agents apps architecture capabilities commands faq glossary osint registry teams technologies)

  @internal_link_regex ~r/@\/([^)\s"]+)/
  @relative_url_regex ~r/\]\((\/[a-zA-Z0-9_\-\/]+\/?)\)/
  @frontmatter_title_regex ~r/^title\s*=\s*"(.+)"/m
  @frontmatter_extra_regex ~r/^\[extra\]/m
  @min_word_count 1_500

  # ──────────────────────────────────────────────────────────────────────
  # Setup helpers - file scanning and link extraction
  # ──────────────────────────────────────────────────────────────────────

  defp all_markdown_files do
    @promo_content_dir
    |> scan_markdown_recursive()
    |> Enum.sort()
  end

  defp scan_markdown_recursive(dir) do
    case File.ls(dir) do
      {:ok, entries} ->
        Enum.flat_map(entries, fn entry ->
          full_path = Path.join(dir, entry)

          cond do
            File.dir?(full_path) ->
              scan_markdown_recursive(full_path)

            String.ends_with?(entry, ".md") ->
              [full_path]

            true ->
              []
          end
        end)

      {:error, _reason} ->
        []
    end
  end

  defp extract_internal_links(file_path) do
    content = File.read!(file_path)
    non_code_lines = lines_outside_code_blocks(content)

    non_code_lines
    |> Enum.flat_map(fn {line, line_number} ->
      Regex.scan(@internal_link_regex, line)
      |> Enum.map(fn [_full_match, target] ->
        %{
          source_file: file_path,
          line_number: line_number,
          target: target,
          type: :internal_at_link
        }
      end)
    end)
  end

  defp extract_relative_url_links(file_path) do
    content = File.read!(file_path)
    non_code_lines = lines_outside_code_blocks(content)

    non_code_lines
    |> Enum.flat_map(fn {line, line_number} ->
      Regex.scan(@relative_url_regex, line)
      |> Enum.map(fn [_full_match, url_path] ->
        %{
          source_file: file_path,
          line_number: line_number,
          target: url_path,
          type: :relative_url
        }
      end)
    end)
  end

  defp lines_outside_code_blocks(content) do
    content
    |> String.split("\n")
    |> Enum.with_index(1)
    |> Enum.reduce({false, []}, fn {line, line_number}, {in_code_block, acc} ->
      if String.starts_with?(String.trim(line), "```") do
        {not in_code_block, acc}
      else
        if in_code_block do
          {in_code_block, acc}
        else
          {in_code_block, [{line, line_number} | acc]}
        end
      end
    end)
    |> elem(1)
    |> Enum.reverse()
  end

  defp resolve_internal_link(target) do
    resolved = Path.join(@promo_content_dir, target)

    cond do
      File.exists?(resolved) ->
        true

      # Handle links without .md extension - try appending it
      not String.ends_with?(target, ".md") and File.exists?(resolved <> ".md") ->
        true

      # Handle directory links - look for _index.md
      not String.ends_with?(target, ".md") and
          File.exists?(Path.join(resolved, "_index.md")) ->
        true

      true ->
        false
    end
  end

  defp resolve_relative_url(url_path) do
    # Strip leading slash and trailing slash
    clean_path =
      url_path
      |> String.trim_leading("/")
      |> String.trim_trailing("/")

    # Skip empty paths (root)
    if clean_path == "" do
      true
    else
      # Try multiple resolution strategies
      base = Path.join(@promo_content_dir, clean_path)

      cond do
        # Direct file match
        File.exists?(base) and not File.dir?(base) ->
          true

        # Directory with _index.md
        File.dir?(base) and File.exists?(Path.join(base, "_index.md")) ->
          true

        # Path as .md file
        File.exists?(base <> ".md") ->
          true

        # Could be a section/page path: e.g., /glossary/term/ -> glossary/term.md
        # or /glossary/term/ -> glossary/term/_index.md
        String.contains?(clean_path, "/") ->
          parts = String.split(clean_path, "/")
          section = List.first(parts)
          rest = Enum.drop(parts, 1) |> Enum.join("/")

          section_dir = Path.join(@promo_content_dir, section)

          cond do
            File.exists?(Path.join(section_dir, rest <> ".md")) ->
              true

            File.exists?(Path.join(section_dir, Path.join(rest, "_index.md"))) ->
              true

            true ->
              false
          end

        true ->
          false
      end
    end
  end

  defp relative_path(full_path) do
    String.replace_prefix(full_path, @promo_content_dir <> "/", "")
  end

  defp extract_frontmatter(file_path) do
    content = File.read!(file_path)

    case String.split(content, "+++", parts: 3) do
      [_before, frontmatter, body] ->
        {:ok, String.trim(frontmatter), String.trim(body)}

      _ ->
        {:error, :no_frontmatter}
    end
  end

  defp count_words(text) do
    text
    |> String.replace(~r/[#\[\]\(\)`*_~|>{}=+\-]/, " ")
    |> String.replace(~r/\s+/, " ")
    |> String.trim()
    |> String.split(" ", trim: true)
    |> length()
  end

  defp format_broken_link(%{source_file: src, line_number: ln, target: target, type: type}) do
    type_label =
      case type do
        :internal_at_link -> "@/ link"
        :relative_url -> "relative URL"
      end

    "  #{relative_path(src)}:#{ln} -> #{target} (#{type_label})"
  end

  # ──────────────────────────────────────────────────────────────────────
  # Tests
  # ──────────────────────────────────────────────────────────────────────

  describe "section structure" do
    test "promo content directory exists" do
      assert File.dir?(@promo_content_dir),
             "Promo content directory not found at #{@promo_content_dir}"
    end

    test "all section _index.md files exist" do
      missing_sections =
        @expected_sections
        |> Enum.reject(fn section ->
          index_path = Path.join([@promo_content_dir, section, "_index.md"])
          File.exists?(index_path)
        end)

      assert missing_sections == [],
             """
             Missing _index.md files for #{length(missing_sections)} section(s):
             #{Enum.map(missing_sections, &"  #{&1}/_index.md") |> Enum.join("\n")}
             """
    end

    test "root _index.md exists" do
      root_index = Path.join(@promo_content_dir, "_index.md")

      assert File.exists?(root_index),
             "Root _index.md not found at #{root_index}"
    end

    test "all expected sections are directories" do
      non_directories =
        @expected_sections
        |> Enum.reject(fn section ->
          section_path = Path.join(@promo_content_dir, section)
          File.dir?(section_path)
        end)

      assert non_directories == [],
             """
             Expected sections that are not directories:
             #{Enum.map(non_directories, &"  #{&1}") |> Enum.join("\n")}
             """
    end

    test "no unexpected top-level directories" do
      {:ok, entries} = File.ls(@promo_content_dir)

      top_level_dirs =
        entries
        |> Enum.filter(fn entry ->
          Path.join(@promo_content_dir, entry) |> File.dir?()
        end)

      unexpected =
        top_level_dirs
        |> Enum.reject(&(&1 in @expected_sections))

      assert unexpected == [],
             """
             Unexpected top-level directories found (not in @expected_sections):
             #{Enum.map(unexpected, &"  #{&1}/") |> Enum.join("\n")}

             If these are intentional, add them to @expected_sections.
             """
    end
  end

  describe "@/ internal link resolution" do
    test "all @/ internal links resolve to existing files" do
      all_files = all_markdown_files()

      broken_links =
        all_files
        |> Enum.flat_map(&extract_internal_links/1)
        |> Enum.reject(fn %{target: target} -> resolve_internal_link(target) end)

      assert broken_links == [],
             """
             Found #{length(broken_links)} broken @/ internal link(s):

             #{Enum.map(broken_links, &format_broken_link/1) |> Enum.join("\n")}

             Each @/path/to/file.md must resolve to an existing file in sites/promo/content/.
             """
    end

    test "at least one @/ internal link exists in the content" do
      all_files = all_markdown_files()

      total_links =
        all_files
        |> Enum.flat_map(&extract_internal_links/1)
        |> length()

      assert total_links > 0,
             "Expected at least one @/ internal link in the promo content, found zero."
    end

    test "@/ links use .md extension consistently" do
      all_files = all_markdown_files()

      links_without_md =
        all_files
        |> Enum.flat_map(&extract_internal_links/1)
        |> Enum.reject(fn %{target: target} ->
          String.ends_with?(target, ".md") or String.ends_with?(target, "/")
        end)

      assert links_without_md == [],
             """
             Found #{length(links_without_md)} @/ link(s) missing .md extension:

             #{Enum.map(links_without_md, &format_broken_link/1) |> Enum.join("\n")}

             Zola @/ links should end with .md for file references or / for section references.
             """
    end
  end

  describe "relative URL link resolution" do
    test "all relative URL links resolve to content" do
      all_files = all_markdown_files()

      # Extract links, filtering out non-content paths (images, css, js, anchors)
      broken_links =
        all_files
        |> Enum.flat_map(&extract_relative_url_links/1)
        |> Enum.reject(fn %{target: target} ->
          # Skip asset paths and API/external paths
          String.starts_with?(target, "/images/") or
            String.starts_with?(target, "/css/") or
            String.starts_with?(target, "/js/") or
            String.starts_with?(target, "/fonts/") or
            String.starts_with?(target, "/static/") or
            String.starts_with?(target, "/api/") or
            String.starts_with?(target, "/favicon") or
            target == "/"
        end)
        |> Enum.reject(fn %{target: target} -> resolve_relative_url(target) end)

      assert broken_links == [],
             """
             Found #{length(broken_links)} broken relative URL link(s):

             #{Enum.map(broken_links, &format_broken_link/1) |> Enum.join("\n")}

             Each relative URL must map to a content file or section in sites/promo/content/.
             """
    end
  end

  describe "frontmatter validity" do
    test "all _index.md files have required frontmatter with title" do
      index_files =
        all_markdown_files()
        |> Enum.filter(&String.ends_with?(&1, "_index.md"))

      files_missing_title =
        Enum.reject(index_files, fn file ->
          case extract_frontmatter(file) do
            {:ok, frontmatter, _body} ->
              Regex.match?(@frontmatter_title_regex, frontmatter)

            {:error, _} ->
              false
          end
        end)

      assert files_missing_title == [],
             """
             Found #{length(files_missing_title)} _index.md file(s) missing 'title' in frontmatter:

             #{Enum.map(files_missing_title, &"  #{relative_path(&1)}") |> Enum.join("\n")}

             Every _index.md must have: title = "Section Title"
             """
    end

    test "all _index.md files have [extra] block in frontmatter" do
      index_files =
        all_markdown_files()
        |> Enum.filter(&String.ends_with?(&1, "_index.md"))

      files_missing_extra =
        Enum.reject(index_files, fn file ->
          case extract_frontmatter(file) do
            {:ok, frontmatter, _body} ->
              Regex.match?(@frontmatter_extra_regex, frontmatter)

            {:error, _} ->
              false
          end
        end)

      assert files_missing_extra == [],
             """
             Found #{length(files_missing_extra)} _index.md file(s) missing [extra] block:

             #{Enum.map(files_missing_extra, &"  #{relative_path(&1)}") |> Enum.join("\n")}

             Every _index.md must have an [extra] block with metadata.
             """
    end

    test "all _index.md files have valid frontmatter delimiters" do
      index_files =
        all_markdown_files()
        |> Enum.filter(&String.ends_with?(&1, "_index.md"))

      files_with_bad_frontmatter =
        Enum.reject(index_files, fn file ->
          content = File.read!(file)
          # Zola frontmatter uses +++ delimiters
          String.starts_with?(String.trim(content), "+++")
        end)

      assert files_with_bad_frontmatter == [],
             """
             Found #{length(files_with_bad_frontmatter)} _index.md file(s) with invalid frontmatter:

             #{Enum.map(files_with_bad_frontmatter, &"  #{relative_path(&1)}") |> Enum.join("\n")}

             Zola frontmatter must start with +++ delimiters.
             """
    end

    test "all individual page .md files have frontmatter with title" do
      page_files =
        all_markdown_files()
        |> Enum.reject(&String.ends_with?(&1, "_index.md"))

      files_missing_title =
        Enum.reject(page_files, fn file ->
          case extract_frontmatter(file) do
            {:ok, frontmatter, _body} ->
              Regex.match?(@frontmatter_title_regex, frontmatter)

            {:error, _} ->
              false
          end
        end)

      assert files_missing_title == [],
             """
             Found #{length(files_missing_title)} page file(s) missing 'title' in frontmatter:

             #{Enum.take(files_missing_title, 20) |> Enum.map(&"  #{relative_path(&1)}") |> Enum.join("\n")}
             #{if length(files_missing_title) > 20, do: "  ... and #{length(files_missing_title) - 20} more", else: ""}
             """
    end
  end

  describe "word count minimum" do
    test "all section _index.md files meet #{@min_word_count} word minimum" do
      section_index_files =
        @expected_sections
        |> Enum.map(fn section ->
          {section, Path.join([@promo_content_dir, section, "_index.md"])}
        end)
        |> Enum.filter(fn {_section, path} -> File.exists?(path) end)

      below_minimum =
        section_index_files
        |> Enum.map(fn {section, path} ->
          case extract_frontmatter(path) do
            {:ok, _frontmatter, body} ->
              {section, count_words(body)}

            {:error, _} ->
              # Count all words if frontmatter extraction fails
              content = File.read!(path)
              {section, count_words(content)}
          end
        end)
        |> Enum.filter(fn {_section, word_count} -> word_count < @min_word_count end)

      assert below_minimum == [],
             """
             Found #{length(below_minimum)} section _index.md file(s) below #{@min_word_count} word minimum:

             #{Enum.map(below_minimum, fn {section, wc} -> "  #{section}/_index.md: #{wc} words (need #{@min_word_count}+)" end) |> Enum.join("\n")}
             """
    end
  end

  describe "orphan page detection" do
    test "every page belongs to a known section" do
      all_files = all_markdown_files()

      orphan_pages =
        all_files
        |> Enum.reject(fn file ->
          rel = relative_path(file)

          # Root _index.md is not an orphan
          rel == "_index.md" or
            Enum.any?(@expected_sections, fn section ->
              String.starts_with?(rel, section <> "/")
            end)
        end)

      assert orphan_pages == [],
             """
             Found #{length(orphan_pages)} orphan page(s) not belonging to any known section:

             #{Enum.map(orphan_pages, &"  #{relative_path(&1)}") |> Enum.join("\n")}

             Every .md file must reside within one of: #{Enum.join(@expected_sections, ", ")}
             """
    end

    test "no empty sections (each section has at least _index.md with content)" do
      # Sections that are intentionally self-contained in their _index.md
      # (content-complete without individual sub-pages)
      leaf_sections = ~w(faq)

      empty_sections =
        @expected_sections
        |> Enum.reject(&(&1 in leaf_sections))
        |> Enum.filter(fn section ->
          section_dir = Path.join(@promo_content_dir, section)

          if File.dir?(section_dir) do
            case File.ls(section_dir) do
              {:ok, entries} ->
                md_files = Enum.filter(entries, &String.ends_with?(&1, ".md"))
                # Only has _index.md or nothing
                md_files == ["_index.md"] or md_files == []

              {:error, _} ->
                true
            end
          else
            true
          end
        end)

      assert empty_sections == [],
             """
             Found #{length(empty_sections)} empty section(s) with no content pages beyond _index.md:

             #{Enum.map(empty_sections, &"  #{&1}/") |> Enum.join("\n")}

             If a section is intentionally self-contained, add it to @leaf_sections.
             """
    end

    test "leaf sections have substantial _index.md content" do
      leaf_sections = ~w(faq)

      thin_leaf_sections =
        leaf_sections
        |> Enum.filter(fn section ->
          index_path = Path.join([@promo_content_dir, section, "_index.md"])

          case extract_frontmatter(index_path) do
            {:ok, _frontmatter, body} ->
              count_words(body) < @min_word_count

            {:error, _} ->
              true
          end
        end)

      assert thin_leaf_sections == [],
             """
             Found #{length(thin_leaf_sections)} leaf section(s) with insufficient _index.md content:

             #{Enum.map(thin_leaf_sections, &"  #{&1}/_index.md") |> Enum.join("\n")}

             Leaf sections must meet the #{@min_word_count} word minimum in their _index.md.
             """
    end
  end

  describe "glossary cross-reference integrity" do
    test "no broken cross-references in glossary terms" do
      glossary_dir = Path.join(@promo_content_dir, "glossary")

      glossary_files =
        case File.ls(glossary_dir) do
          {:ok, entries} ->
            entries
            |> Enum.filter(&String.ends_with?(&1, ".md"))
            |> Enum.reject(&(&1 == "_index.md"))
            |> Enum.map(&Path.join(glossary_dir, &1))

          {:error, _} ->
            []
        end

      broken_refs =
        glossary_files
        |> Enum.flat_map(fn file ->
          # Extract @/ links pointing to other glossary terms
          extract_internal_links(file)
          |> Enum.filter(fn %{target: target} ->
            String.starts_with?(target, "glossary/")
          end)
          |> Enum.reject(fn %{target: target} ->
            resolve_internal_link(target)
          end)
        end)

      assert broken_refs == [],
             """
             Found #{length(broken_refs)} broken glossary cross-reference(s):

             #{Enum.map(broken_refs, &format_broken_link/1) |> Enum.join("\n")}

             Glossary terms that reference other glossary terms must point to existing files.
             """
    end

    test "glossary terms have consistent frontmatter structure" do
      glossary_dir = Path.join(@promo_content_dir, "glossary")

      glossary_term_files =
        case File.ls(glossary_dir) do
          {:ok, entries} ->
            entries
            |> Enum.filter(&String.ends_with?(&1, ".md"))
            |> Enum.reject(&(&1 == "_index.md"))
            |> Enum.map(&Path.join(glossary_dir, &1))

          {:error, _} ->
            []
        end

      files_without_frontmatter =
        glossary_term_files
        |> Enum.reject(fn file ->
          content = File.read!(file)
          String.starts_with?(String.trim(content), "+++")
        end)

      assert files_without_frontmatter == [],
             """
             Found #{length(files_without_frontmatter)} glossary term(s) without valid frontmatter:

             #{Enum.map(files_without_frontmatter, &"  #{relative_path(&1)}") |> Enum.join("\n")}
             """
    end
  end

  describe "content quality metrics" do
    test "total markdown file count is reasonable for the platform" do
      total = all_markdown_files() |> length()

      assert total >= 100,
             "Expected at least 100 markdown files in promo content, found #{total}."

      # Informational: log the total for visibility
      IO.puts("\n    [INFO] Total promo content files: #{total}")
    end

    test "total @/ link count shows healthy cross-referencing" do
      all_files = all_markdown_files()

      total_at_links =
        all_files
        |> Enum.flat_map(&extract_internal_links/1)
        |> length()

      assert total_at_links >= 50,
             "Expected at least 50 @/ internal links for healthy cross-referencing, found #{total_at_links}."

      IO.puts("\n    [INFO] Total @/ internal links: #{total_at_links}")
    end

    test "no duplicate page slugs within the same section" do
      duplicates =
        @expected_sections
        |> Enum.flat_map(fn section ->
          section_dir = Path.join(@promo_content_dir, section)

          case File.ls(section_dir) do
            {:ok, entries} ->
              md_files =
                entries
                |> Enum.filter(&String.ends_with?(&1, ".md"))
                |> Enum.reject(&(&1 == "_index.md"))

              md_files
              |> Enum.group_by(& &1)
              |> Enum.filter(fn {_name, occurrences} -> length(occurrences) > 1 end)
              |> Enum.map(fn {name, _} -> "#{section}/#{name}" end)

            {:error, _} ->
              []
          end
        end)

      assert duplicates == [],
             """
             Found duplicate page slugs within sections:

             #{Enum.map(duplicates, &"  #{&1}") |> Enum.join("\n")}
             """
    end
  end

  describe "link coverage summary" do
    test "comprehensive link coverage report" do
      all_files = all_markdown_files()

      at_links = Enum.flat_map(all_files, &extract_internal_links/1)
      url_links = Enum.flat_map(all_files, &extract_relative_url_links/1)

      broken_at =
        at_links
        |> Enum.reject(fn %{target: target} -> resolve_internal_link(target) end)

      filtered_url_links =
        url_links
        |> Enum.reject(fn %{target: target} ->
          String.starts_with?(target, "/images/") or
            String.starts_with?(target, "/css/") or
            String.starts_with?(target, "/js/") or
            String.starts_with?(target, "/fonts/") or
            String.starts_with?(target, "/static/") or
            String.starts_with?(target, "/api/") or
            String.starts_with?(target, "/favicon") or
            target == "/"
        end)

      broken_url =
        filtered_url_links
        |> Enum.reject(fn %{target: target} -> resolve_relative_url(target) end)

      total_broken = length(broken_at) + length(broken_url)

      IO.puts("""

          ========================================
          PROMO SITE LINK COVERAGE REPORT
          ========================================
          Total markdown files:    #{length(all_files)}
          Total @/ links:          #{length(at_links)}
          Total relative URLs:     #{length(filtered_url_links)}
          ----------------------------------------
          Broken @/ links:         #{length(broken_at)}
          Broken relative URLs:    #{length(broken_url)}
          ----------------------------------------
          TOTAL BROKEN:            #{total_broken}
          STATUS:                  #{if total_broken == 0, do: "PASS", else: "FAIL"}
          ========================================
      """)

      assert total_broken == 0,
             """
             Link coverage check FAILED with #{total_broken} broken link(s).

             Broken @/ links (#{length(broken_at)}):
             #{Enum.map(broken_at, &format_broken_link/1) |> Enum.join("\n")}

             Broken relative URLs (#{length(broken_url)}):
             #{Enum.map(broken_url, &format_broken_link/1) |> Enum.join("\n")}
             """
    end
  end
end
