defmodule PrismaticWeb.GlossaryJSONTest do
  @moduledoc """
  Tests for the GlossaryJSON view module.

  Verifies that the JSON serialization of glossary terms produces
  the correct structure for both index (summary) and show (detail) views.
  """

  use ExUnit.Case, async: true

  alias PrismaticWeb.GlossaryJSON

  @sample_term %{
    id: "actor-model",
    title: "Actor Model",
    description: "A concurrency model for distributed systems",
    content: "The actor model is...",
    category: "concurrency",
    domain: "distributed_systems",
    complexity: "intermediate",
    stability: "stable",
    tags: ["erlang", "elixir", "otp"],
    related_terms: ["genserver", "process"],
    weight: 75,
    date_created: "2026-01-15",
    date_updated: "2026-02-20",
    beam_related: true,
    security_relevant: false,
    content_length: 450,
    indexed_at: "2026-02-22T10:00:00Z"
  }

  # ---------------------------------------------------------------------------
  # index/1
  # ---------------------------------------------------------------------------

  describe "index/1" do
    test "renders list of terms with count" do
      result = GlossaryJSON.index(%{terms: [@sample_term]})

      assert %{terms: terms, count: 1} = result
      assert length(terms) == 1
    end

    test "renders empty list" do
      result = GlossaryJSON.index(%{terms: []})

      assert %{terms: [], count: 0} = result
    end

    test "term summary includes correct fields" do
      result = GlossaryJSON.index(%{terms: [@sample_term]})
      [term] = result.terms

      assert term.id == "actor-model"
      assert term.slug == "actor-model"
      assert term.title == "Actor Model"
      assert term.domain == "distributed_systems"
      assert term.complexity == "intermediate"
      assert term.tags == ["erlang", "elixir", "otp"]
      assert term.date_created == "2026-01-15"
      assert term.date_updated == "2026-02-20"
    end

    test "term summary does NOT include description" do
      result = GlossaryJSON.index(%{terms: [@sample_term]})
      [term] = result.terms

      refute Map.has_key?(term, :description)
      refute Map.has_key?(term, :content)
      refute Map.has_key?(term, :category)
      refute Map.has_key?(term, :stability)
    end

    test "handles multiple terms" do
      term2 = %{@sample_term | id: "genserver", title: "GenServer"}
      term3 = %{@sample_term | id: "supervisor", title: "Supervisor"}

      result = GlossaryJSON.index(%{terms: [@sample_term, term2, term3]})

      assert result.count == 3
      assert length(result.terms) == 3
    end

    test "handles terms with nil fields" do
      nil_term = %{
        id: nil,
        title: nil,
        description: nil,
        domain: nil,
        complexity: nil,
        tags: nil,
        related_terms: nil,
        date_created: nil,
        date_updated: nil,
        beam_related: nil,
        security_relevant: nil,
        content_length: nil
      }

      result = GlossaryJSON.index(%{terms: [nil_term]})

      assert result.count == 1
      [term] = result.terms
      assert term.id == nil
      assert term.tags == nil
    end

    test "handles terms with default empty values" do
      minimal_term = %{
        id: "minimal",
        title: "Minimal",
        description: "",
        domain: "",
        complexity: "",
        tags: [],
        related_terms: [],
        date_created: "",
        date_updated: "",
        beam_related: false,
        security_relevant: false,
        content_length: 0
      }

      result = GlossaryJSON.index(%{terms: [minimal_term]})

      assert result.count == 1
      [term] = result.terms
      assert term.tags == []
    end
  end

  # ---------------------------------------------------------------------------
  # show/1
  # ---------------------------------------------------------------------------

  describe "show/1" do
    test "renders single term with full details" do
      result = GlossaryJSON.show(%{term: @sample_term})

      assert %{term: term} = result
      assert term.id == "actor-model"
      assert term.slug == "actor-model"
      assert term.title == "Actor Model"
      assert term.description == "A concurrency model for distributed systems"
      assert term.domain == "distributed_systems"
      assert term.complexity == "intermediate"
      assert term.category == "concurrency"
      assert term.stability == "stable"
      assert term.tags == ["erlang", "elixir", "otp"]
      assert term.related_terms == ["genserver", "process"]
      assert term.beam_related == true
      assert term.security_relevant == false
      assert term.content_length == 450
      assert term.date_created == "2026-01-15"
      assert term.date_updated == "2026-02-20"
    end

    test "show includes description (unlike index)" do
      result = GlossaryJSON.show(%{term: @sample_term})

      assert Map.has_key?(result.term, :description)
      assert Map.has_key?(result.term, :category)
      assert Map.has_key?(result.term, :stability)
      assert Map.has_key?(result.term, :beam_related)
      assert Map.has_key?(result.term, :security_relevant)
      assert Map.has_key?(result.term, :content_length)
    end

    test "slug is derived from id" do
      result = GlossaryJSON.show(%{term: @sample_term})

      assert result.term.slug == result.term.id
    end

    test "handles term with empty related_terms" do
      term = %{@sample_term | related_terms: []}

      result = GlossaryJSON.show(%{term: term})
      assert result.term.related_terms == []
    end

    test "handles term with empty tags" do
      term = %{@sample_term | tags: []}

      result = GlossaryJSON.show(%{term: term})
      assert result.term.tags == []
    end

    test "preserves boolean fields" do
      beam_term = %{@sample_term | beam_related: true, security_relevant: true}
      result = GlossaryJSON.show(%{term: beam_term})

      assert result.term.beam_related == true
      assert result.term.security_relevant == true
    end
  end
end
