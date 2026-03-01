defmodule Prismatic.Glossary.TermRegistryTest do
  use ExUnit.Case

  alias Prismatic.Glossary.TermRegistry

  @test_terms_table :glossary_terms_test
  @test_search_table :glossary_search_test
  @test_categories_table :glossary_categories_test

  setup do
    # Start a fresh TermRegistry for each test
    # First stop any existing one
    case GenServer.whereis(TermRegistry) do
      nil -> :ok
      pid -> GenServer.stop(pid, :normal)
    end

    # Clean up any leftover ETS tables
    for table <- [:glossary_terms, :glossary_search, :glossary_categories] do
      if :ets.whereis(table) != :undefined do
        :ets.delete(table)
      end
    end

    {:ok, pid} = TermRegistry.start_link([])
    on_exit(fn -> if Process.alive?(pid), do: GenServer.stop(pid, :normal) end)
    {:ok, pid: pid}
  end

  describe "start_link/1" do
    test "starts the registry", %{pid: pid} do
      assert Process.alive?(pid)
    end

    test "creates three ETS tables" do
      assert :ets.whereis(:glossary_terms) != :undefined
      assert :ets.whereis(:glossary_search) != :undefined
      assert :ets.whereis(:glossary_categories) != :undefined
    end
  end

  describe "register_dynamic_term/1" do
    test "registers a valid term" do
      config = %{"slug" => "genserver", "title" => "GenServer", "category" => "elixir"}
      assert :ok = TermRegistry.register_dynamic_term(config)
    end

    test "rejects invalid term" do
      config = %{"foo" => "bar"}
      assert {:error, :invalid_config} = TermRegistry.register_dynamic_term(config)
    end

    test "term is retrievable after registration" do
      config = %{
        "slug" => "genserver",
        "title" => "GenServer",
        "description" => "A generic server",
        "category" => "elixir",
        "tags" => ["otp"]
      }

      :ok = TermRegistry.register_dynamic_term(config)
      assert {:ok, {nil, stored_config}} = TermRegistry.get_term("genserver")
      assert stored_config["title"] == "GenServer"
    end
  end

  describe "register_batch/1" do
    test "registers multiple terms at once" do
      terms = [
        %{"slug" => "genserver", "title" => "GenServer", "category" => "elixir"},
        %{"slug" => "supervisor", "title" => "Supervisor", "category" => "elixir"},
        %{"slug" => "agent", "title" => "Agent", "category" => "elixir"}
      ]

      assert {:ok, 3} = TermRegistry.register_batch(terms)
      assert TermRegistry.count() == 3
    end

    test "skips invalid terms in batch" do
      terms = [
        %{"slug" => "genserver", "title" => "GenServer"},
        %{"invalid" => "no slug or title"},
        %{"slug" => "supervisor", "title" => "Supervisor"}
      ]

      assert {:ok, 2} = TermRegistry.register_batch(terms)
      assert TermRegistry.count() == 2
    end

    test "handles empty batch" do
      assert {:ok, 0} = TermRegistry.register_batch([])
    end
  end

  describe "get_term/1" do
    test "returns term when found" do
      config = %{"slug" => "ets", "title" => "ETS", "category" => "elixir"}
      :ok = TermRegistry.register_dynamic_term(config)

      assert {:ok, {nil, stored}} = TermRegistry.get_term("ets")
      assert stored["title"] == "ETS"
    end

    test "returns error when not found" do
      assert {:error, :not_found} = TermRegistry.get_term("nonexistent")
    end

    test "returns error for nil slug" do
      assert {:error, :not_found} = TermRegistry.get_term(nil)
    end
  end

  describe "list_terms/1" do
    setup do
      terms = [
        %{"slug" => "genserver", "title" => "GenServer", "category" => "elixir"},
        %{"slug" => "phoenix", "title" => "Phoenix", "category" => "web"},
        %{"slug" => "ecto", "title" => "Ecto", "category" => "database"}
      ]

      {:ok, 3} = TermRegistry.register_batch(terms)
      :ok
    end

    test "lists all terms" do
      {:ok, terms} = TermRegistry.list_terms()
      assert length(terms) == 3
    end

    test "filters by category" do
      {:ok, terms} = TermRegistry.list_terms(%{category: "elixir"})
      assert length(terms) == 1
      assert elem(hd(terms), 1)["title"] == "GenServer"
    end

    test "returns all terms with category 'all'" do
      {:ok, terms} = TermRegistry.list_terms(%{category: "all"})
      assert length(terms) == 3
    end

    test "terms are sorted by title" do
      {:ok, terms} = TermRegistry.list_terms()
      titles = Enum.map(terms, fn {_mod, config} -> config["title"] end)
      assert titles == Enum.sort(titles)
    end
  end

  describe "search_terms/1" do
    setup do
      terms = [
        %{
          "slug" => "genserver",
          "title" => "GenServer",
          "description" => "A generic server behaviour",
          "category" => "elixir",
          "tags" => ["otp", "concurrency"]
        },
        %{
          "slug" => "phoenix",
          "title" => "Phoenix Framework",
          "description" => "Web framework for Elixir",
          "category" => "web",
          "tags" => ["web", "framework"]
        },
        %{
          "slug" => "ecto",
          "title" => "Ecto",
          "description" => "Database wrapper and query generator",
          "category" => "database",
          "tags" => ["database", "query"]
        }
      ]

      {:ok, 3} = TermRegistry.register_batch(terms)
      :ok
    end

    test "finds terms by title" do
      {:ok, results} = TermRegistry.search_terms("genserver")
      assert length(results) == 1
    end

    test "finds terms by description" do
      {:ok, results} = TermRegistry.search_terms("web framework")
      assert length(results) == 1
    end

    test "finds terms by category" do
      {:ok, results} = TermRegistry.search_terms("elixir")
      # "elixir" appears in GenServer's category and Phoenix's description
      assert length(results) >= 1
    end

    test "finds terms by tag" do
      {:ok, results} = TermRegistry.search_terms("concurrency")
      assert length(results) == 1
    end

    test "returns empty for no match" do
      {:ok, results} = TermRegistry.search_terms("kubernetes")
      assert results == []
    end
  end

  describe "filter_terms/2" do
    setup do
      terms = [
        %{
          "slug" => "genserver",
          "title" => "GenServer",
          "category" => "elixir",
          "complexity" => "intermediate",
          "beam_related" => true,
          "security_relevant" => false
        },
        %{
          "slug" => "tls",
          "title" => "TLS",
          "category" => "security",
          "complexity" => "advanced",
          "beam_related" => false,
          "security_relevant" => true
        },
        %{
          "slug" => "supervisor",
          "title" => "Supervisor",
          "category" => "elixir",
          "complexity" => "intermediate",
          "beam_related" => true,
          "security_relevant" => false
        }
      ]

      {:ok, 3} = TermRegistry.register_batch(terms)
      :ok
    end

    test "filters by category" do
      {:ok, %{terms: terms}} = TermRegistry.filter_terms(%{category: "elixir"})
      assert length(terms) == 2
    end

    test "returns pagination metadata" do
      {:ok, %{pagination: pagination}} = TermRegistry.filter_terms(%{})
      assert pagination.total_count == 3
      assert pagination.page == 1
      assert pagination.has_next == false
    end

    test "paginates results" do
      {:ok, %{terms: terms, pagination: pagination}} =
        TermRegistry.filter_terms(%{}, %{page: 1, page_size: 2})

      assert length(terms) == 2
      assert pagination.total_count == 3
      assert pagination.total_pages == 2
      assert pagination.has_next == true
    end

    test "second page returns remaining terms" do
      {:ok, %{terms: terms, pagination: pagination}} =
        TermRegistry.filter_terms(%{}, %{page: 2, page_size: 2})

      assert length(terms) == 1
      assert pagination.has_prev == true
      assert pagination.has_next == false
    end
  end

  describe "get_statistics/0" do
    setup do
      terms = [
        %{
          "slug" => "genserver",
          "title" => "GenServer",
          "category" => "elixir",
          "complexity" => "intermediate",
          "beam_related" => true,
          "security_relevant" => false
        },
        %{
          "slug" => "tls",
          "title" => "TLS",
          "category" => "security",
          "complexity" => "advanced",
          "beam_related" => false,
          "security_relevant" => true
        }
      ]

      {:ok, 2} = TermRegistry.register_batch(terms)
      :ok
    end

    test "returns total count" do
      {:ok, stats} = TermRegistry.get_statistics()
      assert stats.total_terms == 2
    end

    test "returns category distribution" do
      {:ok, stats} = TermRegistry.get_statistics()
      assert stats.category_distribution["elixir"] == 1
      assert stats.category_distribution["security"] == 1
    end

    test "returns complexity distribution" do
      {:ok, stats} = TermRegistry.get_statistics()
      assert stats.complexity_distribution["intermediate"] == 1
      assert stats.complexity_distribution["advanced"] == 1
    end

    test "returns beam-related count" do
      {:ok, stats} = TermRegistry.get_statistics()
      assert stats.beam_related_count == 1
    end

    test "returns security-relevant count" do
      {:ok, stats} = TermRegistry.get_statistics()
      assert stats.security_relevant_count == 1
    end

    test "tracks dynamic registration count" do
      {:ok, stats} = TermRegistry.get_statistics()
      assert stats.dynamically_loaded == 2
    end
  end

  describe "count/0" do
    test "returns 0 when empty" do
      assert TermRegistry.count() == 0
    end

    test "returns correct count after registration" do
      terms = [
        %{"slug" => "a", "title" => "A"},
        %{"slug" => "b", "title" => "B"}
      ]

      {:ok, 2} = TermRegistry.register_batch(terms)
      assert TermRegistry.count() == 2
    end
  end

  describe "health_check/0" do
    test "returns empty status when no terms" do
      {:ok, health} = TermRegistry.health_check()
      assert health.status == :empty
      assert health.total_terms == 0
    end

    test "returns healthy when many terms loaded" do
      terms = for i <- 1..850, do: %{"slug" => "term-#{i}", "title" => "Term #{i}"}
      {:ok, _} = TermRegistry.register_batch(terms)

      {:ok, health} = TermRegistry.health_check()
      assert health.status == :healthy
      assert health.total_terms == 850
    end
  end

  describe "terminate/2" do
    test "cleans up ETS tables on stop" do
      pid = GenServer.whereis(TermRegistry)
      GenServer.stop(pid, :normal)

      assert :ets.whereis(:glossary_terms) == :undefined
      assert :ets.whereis(:glossary_search) == :undefined
      assert :ets.whereis(:glossary_categories) == :undefined
    end
  end
end
