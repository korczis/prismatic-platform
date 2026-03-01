defmodule Prismatic.Glossary.TermLoaderTest do
  use ExUnit.Case

  alias Prismatic.Glossary.{TermLoader, TermRegistry}

  @test_dir Path.join(System.tmp_dir!(), "term_loader_test_#{System.unique_integer([:positive])}")

  setup do
    # Ensure clean TermRegistry
    case GenServer.whereis(TermRegistry) do
      nil -> :ok
      pid -> GenServer.stop(pid, :normal)
    end

    for table <- [:glossary_terms, :glossary_search, :glossary_categories] do
      if :ets.whereis(table) != :undefined, do: :ets.delete(table)
    end

    {:ok, _pid} = TermRegistry.start_link([])

    # Create test directory with sample markdown files
    File.rm_rf!(@test_dir)
    File.mkdir_p!(@test_dir)

    on_exit(fn ->
      File.rm_rf!(@test_dir)

      case GenServer.whereis(TermRegistry) do
        nil -> :ok
        pid -> GenServer.stop(pid, :normal)
      end
    end)

    :ok
  end

  defp write_term_file(slug, title, opts \\ []) do
    category = Keyword.get(opts, :category, "general")
    description = Keyword.get(opts, :description, "A test term")
    tags = Keyword.get(opts, :tags, [])
    content = Keyword.get(opts, :content, "Some content about #{title}.")

    tags_toml =
      if tags != [] do
        formatted = Enum.map_join(tags, ", ", &~s("#{&1}"))
        ~s(tags = [#{formatted}])
      else
        ""
      end

    markdown = """
    +++
    title = "#{title}"
    weight = 50

    [extra]
    description = "#{description}"
    category = "#{category}"
    complexity = "intermediate"
    #{tags_toml}
    +++

    #{content}
    """

    File.write!(Path.join(@test_dir, "#{slug}.md"), markdown)
  end

  describe "parse_file/1" do
    test "parses a valid markdown file" do
      write_term_file("genserver", "GenServer",
        category: "elixir",
        description: "A generic server behaviour",
        tags: ["otp", "concurrency"]
      )

      {:ok, config} = TermLoader.parse_file(Path.join(@test_dir, "genserver.md"))

      assert config["slug"] == "genserver"
      assert config["title"] == "GenServer"
      assert config["description"] == "A generic server behaviour"
      assert config["category"] == "elixir"
      assert config["complexity"] == "intermediate"
      assert "otp" in config["tags"]
      assert "concurrency" in config["tags"]
      assert config["content_length"] > 0
    end

    test "handles file without frontmatter" do
      File.write!(Path.join(@test_dir, "plain.md"), "Just some content without frontmatter.")

      {:ok, config} = TermLoader.parse_file(Path.join(@test_dir, "plain.md"))

      assert config["slug"] == "plain"
      assert config["title"] == "plain"
      assert config["content"] == "Just some content without frontmatter."
    end

    test "returns error for nonexistent file" do
      assert {:error, :enoent} = TermLoader.parse_file(Path.join(@test_dir, "nonexistent.md"))
    end

    test "extracts slug from filename" do
      write_term_file("my-complex-term", "My Complex Term")
      {:ok, config} = TermLoader.parse_file(Path.join(@test_dir, "my-complex-term.md"))
      assert config["slug"] == "my-complex-term"
    end

    test "defaults missing fields" do
      File.write!(Path.join(@test_dir, "minimal.md"), """
      +++
      title = "Minimal"
      +++

      Content here.
      """)

      {:ok, config} = TermLoader.parse_file(Path.join(@test_dir, "minimal.md"))

      assert config["slug"] == "minimal"
      assert config["title"] == "Minimal"
      assert config["category"] == "general"
      assert config["complexity"] == "intermediate"
      assert config["stability"] == "stable"
      assert config["tags"] == []
      assert config["related_terms"] == []
      assert config["beam_related"] == false
      assert config["security_relevant"] == false
    end
  end

  describe "load_all/1" do
    test "loads all markdown files into registry" do
      write_term_file("genserver", "GenServer", category: "elixir")
      write_term_file("supervisor", "Supervisor", category: "elixir")
      write_term_file("ecto", "Ecto", category: "database")

      {:ok, stats} = TermLoader.load_all(glossary_dir: @test_dir)

      assert stats.total_parsed == 3
      assert stats.registered == 3
      assert stats.failed == 0
      assert stats.duration_ms >= 0
      assert TermRegistry.count() == 3
    end

    test "skips _index.md files" do
      write_term_file("genserver", "GenServer")
      File.write!(Path.join(@test_dir, "_index.md"), "# Glossary Index\n\nOverview.")

      {:ok, stats} = TermLoader.load_all(glossary_dir: @test_dir)

      assert stats.total_parsed == 1
      assert stats.registered == 1
    end

    test "skips non-md files" do
      write_term_file("genserver", "GenServer")
      File.write!(Path.join(@test_dir, "notes.txt"), "Some notes")

      {:ok, stats} = TermLoader.load_all(glossary_dir: @test_dir)

      assert stats.total_parsed == 1
    end

    test "handles empty directory" do
      {:ok, stats} = TermLoader.load_all(glossary_dir: @test_dir)

      assert stats.total_parsed == 0
      assert stats.registered == 0
    end

    test "handles nonexistent directory" do
      {:ok, stats} = TermLoader.load_all(glossary_dir: "/nonexistent/path")

      assert stats.total_parsed == 0
      assert stats.registered == 0
    end

    test "terms are searchable after loading" do
      write_term_file("genserver", "GenServer",
        category: "elixir",
        description: "A generic server behaviour"
      )

      {:ok, _} = TermLoader.load_all(glossary_dir: @test_dir)

      {:ok, results} = TermRegistry.search_terms("genserver")
      assert length(results) == 1

      {nil, config} = hd(results)
      assert config["title"] == "GenServer"
    end

    test "terms are filterable after loading" do
      write_term_file("genserver", "GenServer", category: "elixir")
      write_term_file("tls", "TLS", category: "security")

      {:ok, _} = TermLoader.load_all(glossary_dir: @test_dir)

      {:ok, %{terms: elixir_terms}} = TermRegistry.filter_terms(%{category: "elixir"})
      assert length(elixir_terms) == 1
    end

    test "calls progress callback" do
      write_term_file("a", "A")
      write_term_file("b", "B")
      write_term_file("c", "C")

      progress_counts = :ets.new(:progress_test, [:set, :public])

      {:ok, _} =
        TermLoader.load_all(
          glossary_dir: @test_dir,
          batch_size: 2,
          on_progress: fn count ->
            :ets.insert(progress_counts, {:last_count, count})
          end
        )

      [{:last_count, final}] = :ets.lookup(progress_counts, :last_count)
      assert final == 3
      :ets.delete(progress_counts)
    end

    test "respects batch_size option" do
      for i <- 1..10 do
        write_term_file("term-#{i}", "Term #{i}")
      end

      {:ok, stats} = TermLoader.load_all(glossary_dir: @test_dir, batch_size: 3)

      assert stats.total_parsed == 10
      assert stats.registered == 10
    end
  end
end
