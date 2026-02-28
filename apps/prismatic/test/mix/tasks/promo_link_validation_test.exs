defmodule Mix.Tasks.Promo.LinkValidationTest do
  use ExUnit.Case, async: true

  @moduletag :promo
  @moduletag :integration

  # Resolve project root: navigate up from apps/prismatic/test/mix/tasks/
  @project_root Path.expand("../../../../..", __DIR__)
  @content_root Path.join(@project_root, "sites/promo/content")
  @applications_root Path.join(@content_root, "applications")

  describe "internal link validation for application category indexes" do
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

    for category <- @categories do
      test "#{category}/_index.md has no broken internal links" do
        path = Path.join([@applications_root, unquote(category), "_index.md"])

        if File.exists?(path) do
          content = File.read!(path)
          broken_links = find_broken_internal_links(content)

          assert broken_links == [],
                 "#{unquote(category)}/_index.md has broken internal links:\n" <>
                   Enum.map_join(broken_links, "\n", fn {link, reason} ->
                     "  - #{link} (#{reason})"
                   end)
        else
          flunk("File not found: #{path}")
        end
      end
    end
  end

  describe "glossary link validation" do
    test "all glossary references in application indexes resolve to existing files" do
      glossary_root = Path.join(@content_root, "glossary")

      if File.dir?(glossary_root) do
        broken =
          list_application_indexes()
          |> Enum.flat_map(fn path ->
            content = File.read!(path)
            relative = Path.relative_to(path, @applications_root)

            extract_glossary_links(content)
            |> Enum.reject(fn slug ->
              target = Path.join(glossary_root, "#{slug}.md")
              # Also check _index.md for section-style glossary entries
              target_index = Path.join([glossary_root, slug, "_index.md"])
              File.exists?(target) or File.exists?(target_index)
            end)
            |> Enum.map(fn slug -> {relative, slug} end)
          end)

        assert broken == [],
               "Broken glossary links found:\n" <>
                 Enum.map_join(broken, "\n", fn {file, slug} ->
                   "  - #{file} -> @/glossary/#{slug}.md"
                 end)
      end
    end
  end

  describe "application cross-reference validation" do
    test "all application cross-references in indexes resolve to existing files" do
      broken =
        list_application_indexes()
        |> Enum.flat_map(fn path ->
          content = File.read!(path)
          relative = Path.relative_to(path, @applications_root)

          extract_application_links(content)
          |> Enum.reject(fn app_path ->
            target = Path.join(@content_root, app_path)
            File.exists?(target)
          end)
          |> Enum.map(fn app_path -> {relative, app_path} end)
        end)

      assert broken == [],
             "Broken application cross-references found:\n" <>
               Enum.map_join(broken, "\n", fn {file, app_path} ->
                 "  - #{file} -> @/#{app_path}"
               end)
    end
  end

  describe "frontmatter structure validation" do
    test "all category indexes have required frontmatter fields" do
      required_fields = ["title", "description"]
      required_extra_fields = ["author", "reading_time", "difficulty"]

      issues =
        list_application_indexes()
        |> Enum.flat_map(fn path ->
          content = File.read!(path)
          relative = Path.relative_to(path, @applications_root)
          {frontmatter, _body} = split_frontmatter(content)

          missing_root =
            required_fields
            |> Enum.reject(fn field ->
              String.contains?(frontmatter, "#{field} = ")
            end)

          missing_extra =
            if String.contains?(frontmatter, "[extra]") do
              required_extra_fields
              |> Enum.reject(fn field ->
                String.contains?(frontmatter, "#{field} = ")
              end)
            else
              required_extra_fields
            end

          all_missing = missing_root ++ missing_extra

          if all_missing == [] do
            []
          else
            [{relative, all_missing}]
          end
        end)

      assert issues == [],
             "Category indexes missing required frontmatter fields:\n" <>
               Enum.map_join(issues, "\n", fn {file, fields} ->
                 "  - #{file}: missing #{Enum.join(fields, ", ")}"
               end)
    end

    test "all category indexes use correct template" do
      issues =
        list_application_indexes()
        |> Enum.flat_map(fn path ->
          content = File.read!(path)
          relative = Path.relative_to(path, @applications_root)

          if String.contains?(content, "template = \"applications/category-list.html\"") do
            []
          else
            [relative]
          end
        end)

      assert issues == [],
             "Category indexes missing template = \"applications/category-list.html\":\n" <>
               Enum.map_join(issues, "\n", &"  - #{&1}")
    end

    test "all category indexes have page_template for child pages" do
      issues =
        list_application_indexes()
        |> Enum.flat_map(fn path ->
          content = File.read!(path)
          relative = Path.relative_to(path, @applications_root)

          if String.contains?(content, "page_template = ") do
            []
          else
            [relative]
          end
        end)

      assert issues == [],
             "Category indexes missing page_template:\n" <>
               Enum.map_join(issues, "\n", &"  - #{&1}")
    end
  end

  describe "content structure validation" do
    test "all category indexes contain required academic sections" do
      required_patterns = [
        {"Abstract", ~r/^## Abstract/m},
        {"Introduction", ~r/^## Introduction/m},
        {"Domain Taxonomy", ~r/^## (Research )?Domain Taxonomy/m},
        {"Contents", ~r/^## Contents/m},
        {"References", ~r/^## References/m}
      ]

      issues =
        list_application_indexes()
        |> Enum.flat_map(fn path ->
          content = File.read!(path)
          relative = Path.relative_to(path, @applications_root)

          missing =
            required_patterns
            |> Enum.reject(fn {_name, pattern} ->
              Regex.match?(pattern, content)
            end)
            |> Enum.map(fn {name, _} -> name end)

          if missing == [] do
            []
          else
            [{relative, missing}]
          end
        end)

      assert issues == [],
             "Category indexes missing required academic sections:\n" <>
               Enum.map_join(issues, "\n", fn {file, sections} ->
                 "  - #{file}: missing #{Enum.join(sections, ", ")}"
               end)
    end

    test "all category indexes reference NABLA framework" do
      issues =
        list_application_indexes()
        |> Enum.flat_map(fn path ->
          content = File.read!(path)
          relative = Path.relative_to(path, @applications_root)

          # Check for NABLA axiom references - at least one of the key axioms
          has_nabla =
            String.contains?(content, "Signal Plurality") or
              String.contains?(content, "Contradiction Preservation") or
              String.contains?(content, "NABLA") or
              String.contains?(content, "nabla")

          if has_nabla, do: [], else: [relative]
        end)

      assert issues == [],
             "Category indexes missing NABLA framework references:\n" <>
               Enum.map_join(issues, "\n", &"  - #{&1}")
    end

    test "all category indexes have Connect & Contribute footer" do
      issues =
        list_application_indexes()
        |> Enum.flat_map(fn path ->
          content = File.read!(path)
          relative = Path.relative_to(path, @applications_root)

          if String.contains?(content, "Connect & Contribute") do
            []
          else
            [relative]
          end
        end)

      assert issues == [],
             "Category indexes missing Connect & Contribute footer:\n" <>
               Enum.map_join(issues, "\n", &"  - #{&1}")
    end
  end

  describe "application article cross-reference validation" do
    test "all application articles have Related Applications section" do
      missing =
        list_application_articles()
        |> Enum.flat_map(fn path ->
          content = File.read!(path)
          relative = Path.relative_to(path, @applications_root)

          if String.contains?(content, "## Related Applications") do
            []
          else
            [relative]
          end
        end)

      assert missing == [],
             "Application articles missing '## Related Applications' section:\n" <>
               Enum.map_join(Enum.take(missing, 10), "\n", &"  - #{&1}") <>
               if(length(missing) > 10, do: "\n  ... and #{length(missing) - 10} more", else: "")
    end

    test "all application articles have Further Reading section" do
      missing =
        list_application_articles()
        |> Enum.flat_map(fn path ->
          content = File.read!(path)
          relative = Path.relative_to(path, @applications_root)

          if String.contains?(content, "## Further Reading") do
            []
          else
            [relative]
          end
        end)

      assert missing == [],
             "Application articles missing '## Further Reading' section:\n" <>
               Enum.map_join(Enum.take(missing, 10), "\n", &"  - #{&1}") <>
               if(length(missing) > 10, do: "\n  ... and #{length(missing) - 10} more", else: "")
    end

    test "all Related Applications sections link to articles in OTHER categories" do
      issues =
        list_application_articles()
        |> Enum.flat_map(fn path ->
          content = File.read!(path)
          relative = Path.relative_to(path, @applications_root)
          category = relative |> String.split("/") |> List.first()

          # Extract cross-reference links from Related Applications section
          case Regex.run(~r/## Related Applications.*?(?=## |---|\z)/s, content) do
            [section] ->
              links =
                Regex.scan(~r/@\/applications\/([^\/]+)\//, section)
                |> Enum.map(fn [_, cat] -> cat end)
                |> Enum.uniq()

              same_category = Enum.filter(links, &(&1 == category))

              if same_category != [] do
                [{relative, "links to same category: #{Enum.join(same_category, ", ")}"}]
              else
                []
              end

            _ ->
              []
          end
        end)

      assert issues == [],
             "Related Applications sections with same-category links:\n" <>
               Enum.map_join(issues, "\n", fn {file, reason} ->
                 "  - #{file}: #{reason}"
               end)
    end

    test "all application articles have at least 3 cross-references (@/ links)" do
      low_crossref =
        list_application_articles()
        |> Enum.flat_map(fn path ->
          content = File.read!(path)
          relative = Path.relative_to(path, @applications_root)
          crossref_count = Regex.scan(~r/@\//, content) |> length()

          if crossref_count >= 3 do
            []
          else
            [{relative, crossref_count}]
          end
        end)

      assert low_crossref == [],
             "Application articles with fewer than 3 cross-references:\n" <>
               Enum.map_join(Enum.take(low_crossref, 10), "\n", fn {file, count} ->
                 "  - #{file}: #{count} refs"
               end) <>
               if(length(low_crossref) > 10,
                 do: "\n  ... and #{length(low_crossref) - 10} more",
                 else: ""
               )
    end

    test "all application article cross-references resolve to existing files" do
      broken =
        list_application_articles()
        |> Enum.flat_map(fn path ->
          content = File.read!(path)
          relative = Path.relative_to(path, @applications_root)

          find_broken_internal_links(content)
          |> Enum.map(fn {link, reason} -> {relative, link, reason} end)
        end)

      assert broken == [],
             "Application articles with broken cross-references:\n" <>
               Enum.map_join(Enum.take(broken, 10), "\n", fn {file, link, reason} ->
                 "  - #{file}: #{link} (#{reason})"
               end) <>
               if(length(broken) > 10,
                 do: "\n  ... and #{length(broken) - 10} more",
                 else: ""
               )
    end

    test "Further Reading sections link back to category index" do
      missing_backlinks =
        list_application_articles()
        |> Enum.flat_map(fn path ->
          content = File.read!(path)
          relative = Path.relative_to(path, @applications_root)
          category = relative |> String.split("/") |> List.first()

          case Regex.run(~r/## Further Reading.*?(?=## |---|\z)/s, content) do
            [section] ->
              if String.contains?(section, "@/applications/#{category}/_index.md") do
                []
              else
                [relative]
              end

            _ ->
              [relative]
          end
        end)

      assert missing_backlinks == [],
             "Articles missing category index back-link in Further Reading:\n" <>
               Enum.map_join(Enum.take(missing_backlinks, 10), "\n", &"  - #{&1}") <>
               if(length(missing_backlinks) > 10,
                 do: "\n  ... and #{length(missing_backlinks) - 10} more",
                 else: ""
               )
    end
  end

  describe "Zola frontmatter compliance" do
    test "no _index.md files use [taxonomies] block" do
      issues =
        list_application_indexes()
        |> Enum.flat_map(fn path ->
          content = File.read!(path)
          relative = Path.relative_to(path, @applications_root)

          {frontmatter, _body} = split_frontmatter(content)

          if String.contains?(frontmatter, "[taxonomies]") do
            [relative]
          else
            []
          end
        end)

      assert issues == [],
             "_index.md files must NOT use [taxonomies] (Zola constraint):\n" <>
               Enum.map_join(issues, "\n", &"  - #{&1}")
    end

    test "no _index.md files have date in root frontmatter" do
      issues =
        list_application_indexes()
        |> Enum.flat_map(fn path ->
          content = File.read!(path)
          relative = Path.relative_to(path, @applications_root)

          {frontmatter, _body} = split_frontmatter(content)

          # Check for date = in root (before [extra])
          root_section =
            case String.split(frontmatter, "[extra]", parts: 2) do
              [root, _extra] -> root
              [root] -> root
            end

          if Regex.match?(~r/^date\s*=\s*/m, root_section) do
            [relative]
          else
            []
          end
        end)

      assert issues == [],
             "_index.md files must NOT have 'date' in root frontmatter (Zola constraint):\n" <>
               Enum.map_join(issues, "\n", &"  - #{&1}")
    end
  end

  # --- Helpers ---

  defp list_application_indexes do
    Path.join(@applications_root, "*/_index.md")
    |> Path.wildcard()
    |> Enum.sort()
  end

  defp list_application_articles do
    Path.join(@applications_root, "*/*.md")
    |> Path.wildcard()
    |> Enum.reject(fn path -> Path.basename(path) == "_index.md" end)
    |> Enum.sort()
  end

  defp find_broken_internal_links(content) do
    # Extract all @/path/file.md links
    Regex.scan(~r/\(@\/([^)]+)\)/, content)
    |> Enum.map(fn [_full, path] -> path end)
    |> Enum.uniq()
    |> Enum.flat_map(fn link_path ->
      target = Path.join(@content_root, link_path)

      cond do
        File.exists?(target) ->
          []

        # Check if it's a section reference (e.g., glossary/term.md -> glossary/term/_index.md)
        String.ends_with?(link_path, ".md") ->
          dir_path = String.replace_suffix(link_path, ".md", "")
          index_path = Path.join(@content_root, Path.join(dir_path, "_index.md"))

          if File.exists?(index_path) do
            []
          else
            [{link_path, "file not found"}]
          end

        true ->
          [{link_path, "file not found"}]
      end
    end)
  end

  defp extract_glossary_links(content) do
    Regex.scan(~r/@\/glossary\/([^.)]+)\.md/, content)
    |> Enum.map(fn [_full, slug] -> slug end)
    |> Enum.uniq()
  end

  defp extract_application_links(content) do
    Regex.scan(~r/@\/(applications\/[^)]+\.md)/, content)
    |> Enum.map(fn [_full, path] -> path end)
    |> Enum.uniq()
  end

  defp split_frontmatter(content) do
    case Regex.run(~r/\A\+\+\+\n(.*?)\n\+\+\+\n?(.*)\z/s, content) do
      [_, frontmatter, body] -> {frontmatter, body}
      _ -> {"", content}
    end
  end
end
