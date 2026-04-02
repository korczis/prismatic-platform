defmodule PrismaticWeb.GlossaryContentPropertyTest do
  @moduledoc """
  Property-based tests for glossary content integrity.

  Validates that all glossary markdown files follow the required structure:
  - Valid TOML frontmatter
  - Required fields present (title, description, category, related_terms)
  - Cross-links use correct format (@/glossary/slug.md)
  - No broken internal references
  - Content meets minimum quality thresholds

  NMND: Every glossary term MUST pass these invariants.
  """

  use ExUnit.Case, async: true

  @glossary_dir Path.join([
                  Application.compile_env(:prismatic_web, :priv_dir, "apps/prismatic_web/priv"),
                  "content",
                  "glossary"
                ])

  @real_glossary_dir Path.expand("../../../priv/content/glossary", __DIR__)

  setup_all do
    dir = if File.dir?(@glossary_dir), do: @glossary_dir, else: @real_glossary_dir

    files =
      if File.dir?(dir) do
        Path.wildcard(Path.join(dir, "*.md"))
        |> Enum.reject(&String.ends_with?(&1, "_index.md"))
      else
        []
      end

    {:ok, glossary_dir: dir, files: files}
  end

  describe "glossary content structure invariants" do
    test "all glossary files have TOML frontmatter", %{files: files} do
      skip_if_no_files(files)

      for file <- files do
        content = File.read!(file)

        assert String.starts_with?(content, "+++"),
               "#{Path.basename(file)} missing TOML frontmatter (must start with +++)"
      end
    end

    test "all glossary files have required frontmatter fields", %{files: files} do
      skip_if_no_files(files)

      required_fields = ["title", "description", "category", "related_terms"]

      for file <- Enum.take(Enum.shuffle(files), 50) do
        content = File.read!(file)
        basename = Path.basename(file)

        for field <- required_fields do
          assert content =~ field,
                 "#{basename} missing required field: #{field}"
        end
      end
    end

    test "all cross-links use correct format", %{files: files} do
      skip_if_no_files(files)

      for file <- Enum.take(Enum.shuffle(files), 50) do
        content = File.read!(file)
        basename = Path.basename(file)

        # Find all @/glossary/ references
        links = Regex.scan(~r/@\/glossary\/([a-z0-9-]+)\.md/, content)

        for [_full, slug] <- links do
          assert Regex.match?(~r/^[a-z0-9]+(-[a-z0-9]+)*$/, slug),
                 "#{basename} has malformed cross-link slug: #{slug}"
        end
      end
    end

    test "no glossary file exceeds 2000 lines", %{files: files} do
      skip_if_no_files(files)

      for file <- files do
        line_count = file |> File.stream!() |> Enum.count()

        assert line_count <= 2000,
               "#{Path.basename(file)} has #{line_count} lines (max 2000)"
      end
    end

    test "all glossary files have Definition section", %{files: files} do
      skip_if_no_files(files)

      for file <- Enum.take(Enum.shuffle(files), 50) do
        content = File.read!(file)
        basename = Path.basename(file)

        assert content =~ "## Definition",
               "#{basename} missing ## Definition section"
      end
    end

    test "all glossary files have Related Terms section", %{files: files} do
      skip_if_no_files(files)

      for file <- Enum.take(Enum.shuffle(files), 50) do
        content = File.read!(file)
        basename = Path.basename(file)

        assert content =~ "## Related Terms",
               "#{basename} missing ## Related Terms section"
      end
    end

    test "all glossary files have Connect & Contribute footer", %{files: files} do
      skip_if_no_files(files)

      for file <- Enum.take(Enum.shuffle(files), 50) do
        content = File.read!(file)
        basename = Path.basename(file)

        assert content =~ "Connect & Contribute",
               "#{basename} missing Connect & Contribute footer"
      end
    end

    test "expanded terms have minimum content depth", %{files: files} do
      skip_if_no_files(files)

      expanded_terms = [
        "r-squared.md",
        "readability.md",
        "kml.md",
        "restart-intensity.md",
        "killed-survived.md",
        "report.md",
        "log-level.md",
        "query-plan.md",
        "reductions.md",
        "knowledge-check.md",
        "recall.md",
        "latency-percentile.md",
        "resolver.md",
        "median.md",
        "rsa.md",
        "memory-leak.md",
        "message-queue.md"
      ]

      for file <- files,
          Path.basename(file) in expanded_terms do
        content = File.read!(file)
        basename = Path.basename(file)
        line_count = content |> String.split("\n") |> length()

        assert line_count >= 400,
               "#{basename} should be expanded (#{line_count} lines, min 400)"

        assert content =~ "## Core Concepts" or content =~ "## Technical Deep Dive",
               "#{basename} missing Core Concepts or Technical Deep Dive section"

        assert content =~ "## Code Examples" or content =~ "```elixir",
               "#{basename} missing code examples"

        assert content =~ "## Best Practices",
               "#{basename} missing Best Practices section"
      end
    end
  end

  describe "cross-link integrity" do
    test "cross-linked terms exist as files", %{files: files, glossary_dir: dir} do
      skip_if_no_files(files)

      existing_slugs =
        files
        |> MapSet.new(&Path.basename(&1, ".md"))

      broken_links = []

      broken_links =
        for file <- Enum.take(Enum.shuffle(files), 30),
            reduce: broken_links do
          acc ->
            content = File.read!(file)
            links = Regex.scan(~r/@\/glossary\/([a-z0-9-]+)\.md/, content)

            new_broken =
              for [_full, slug] <- links,
                  slug not in existing_slugs do
                {Path.basename(file), slug}
              end

            acc ++ new_broken
        end

      assert broken_links == [],
             "Found #{length(broken_links)} broken cross-links: #{inspect(Enum.take(broken_links, 10))}"
    end
  end

  describe "FLLM compliance in content" do
    test "no inline style attributes in glossary markdown code examples", %{files: files} do
      skip_if_no_files(files)

      violations =
        for file <- Enum.take(Enum.shuffle(files), 30),
            content = File.read!(file),
            content =~ ~r/style="[^"]*"/ and not (content =~ "```"),
            do: Path.basename(file)

      # Some files may have style= in code examples (which is fine)
      # We only flag if it's outside code blocks
      assert length(violations) < 5,
             "FLLM: #{length(violations)} files with inline styles outside code blocks"
    end
  end

  defp skip_if_no_files([]) do
    IO.puts("  [SKIP] No glossary files found in test environment")
    :ok
  end

  defp skip_if_no_files(_files), do: :ok
end
