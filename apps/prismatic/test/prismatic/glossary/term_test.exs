defmodule Prismatic.Glossary.TermTest do
  use ExUnit.Case, async: true

  alias Prismatic.Glossary.Term

  describe "validate_config/1" do
    test "accepts valid atom-key config" do
      config = %{slug: "genserver", title: "GenServer"}
      assert :ok = Term.validate_config(config)
    end

    test "accepts valid string-key config" do
      config = %{"slug" => "genserver", "title" => "GenServer"}
      assert :ok = Term.validate_config(config)
    end

    test "rejects config without slug" do
      config = %{title: "GenServer"}
      assert {:error, :invalid_config} = Term.validate_config(config)
    end

    test "rejects config without title" do
      config = %{slug: "genserver"}
      assert {:error, :invalid_config} = Term.validate_config(config)
    end

    test "rejects completely invalid config" do
      assert {:error, :invalid_config} = Term.validate_config(%{foo: "bar"})
      assert {:error, :invalid_config} = Term.validate_config("not a map")
    end
  end

  describe "__validate_config__!/1" do
    test "raises on missing slug" do
      assert_raise ArgumentError, ~r/must include :slug/, fn ->
        Term.__validate_config__!(%{title: "Test"})
      end
    end

    test "raises on non-string slug" do
      assert_raise ArgumentError, ~r/must be a string/, fn ->
        Term.__validate_config__!(%{slug: :atom_slug, title: "Test"})
      end
    end

    test "raises on missing title" do
      assert_raise ArgumentError, ~r/must include :title/, fn ->
        Term.__validate_config__!(%{slug: "test"})
      end
    end

    test "raises on non-string title" do
      assert_raise ArgumentError, ~r/must be a string/, fn ->
        Term.__validate_config__!(%{slug: "test", title: 123})
      end
    end

    test "raises on non-list tags" do
      assert_raise ArgumentError, ~r/must be a list/, fn ->
        Term.__validate_config__!(%{slug: "test", title: "Test", tags: "not a list"})
      end
    end

    test "raises on non-list related_terms" do
      assert_raise ArgumentError, ~r/must be a list/, fn ->
        Term.__validate_config__!(%{slug: "test", title: "Test", related_terms: "not a list"})
      end
    end

    test "accepts valid full config" do
      config = %{
        slug: "genserver",
        title: "GenServer",
        description: "A server",
        tags: ["otp", "elixir"],
        related_terms: ["supervisor"]
      }

      assert :ok = Term.__validate_config__!(config)
    end
  end

  describe "matches_search?/2" do
    setup do
      config = %{
        title: "GenServer",
        description: "A generic server process behaviour",
        category: "elixir",
        tags: ["otp", "concurrency"]
      }

      {:ok, config: config}
    end

    test "matches on title", %{config: config} do
      assert Term.matches_search?(config, "genserver")
      assert Term.matches_search?(config, "GenServer")
      assert Term.matches_search?(config, "gen")
    end

    test "matches on description", %{config: config} do
      assert Term.matches_search?(config, "generic server")
      assert Term.matches_search?(config, "behaviour")
    end

    test "matches on category", %{config: config} do
      assert Term.matches_search?(config, "elixir")
    end

    test "matches on tags", %{config: config} do
      assert Term.matches_search?(config, "otp")
      assert Term.matches_search?(config, "concurrency")
    end

    test "does not match unrelated query", %{config: config} do
      refute Term.matches_search?(config, "kubernetes")
    end

    test "empty query matches everything", %{config: config} do
      assert Term.matches_search?(config, "")
    end

    test "works with string-key maps" do
      config = %{
        "title" => "GenServer",
        "description" => "A server",
        "category" => "elixir",
        "tags" => ["otp"]
      }

      assert Term.matches_search?(config, "genserver")
    end
  end

  describe "matches_filters?/2" do
    setup do
      config = %{
        category: "elixir",
        domain: "beam",
        complexity: "intermediate",
        beam_related: true,
        security_relevant: false,
        tags: ["otp", "concurrency"]
      }

      {:ok, config: config}
    end

    test "matches category filter", %{config: config} do
      assert Term.matches_filters?(config, category: "elixir")
      refute Term.matches_filters?(config, category: "security")
    end

    test "matches 'all' category", %{config: config} do
      assert Term.matches_filters?(config, category: "all")
    end

    test "matches domain filter", %{config: config} do
      assert Term.matches_filters?(config, domain: "beam")
      refute Term.matches_filters?(config, domain: "web")
    end

    test "matches complexity filter", %{config: config} do
      assert Term.matches_filters?(config, complexity: "intermediate")
      refute Term.matches_filters?(config, complexity: "advanced")
    end

    test "matches beam_related filter", %{config: config} do
      assert Term.matches_filters?(config, beam_related: true)
      refute Term.matches_filters?(config, beam_related: false)
    end

    test "matches security_relevant filter", %{config: config} do
      assert Term.matches_filters?(config, security_relevant: false)
      refute Term.matches_filters?(config, security_relevant: true)
    end

    test "matches tag filter", %{config: config} do
      assert Term.matches_filters?(config, tag: "otp")
      refute Term.matches_filters?(config, tag: "python")
    end

    test "matches combined filters", %{config: config} do
      assert Term.matches_filters?(config, category: "elixir", beam_related: true)
      refute Term.matches_filters?(config, category: "elixir", beam_related: false)
    end

    test "ignores unknown filters", %{config: config} do
      assert Term.matches_filters?(config, unknown_key: "value")
    end
  end

  describe "valid_categories/0" do
    test "returns a list of category strings" do
      categories = Term.valid_categories()
      assert is_list(categories)
      assert "elixir" in categories
      assert "security" in categories
      assert "general" in categories
    end
  end
end
