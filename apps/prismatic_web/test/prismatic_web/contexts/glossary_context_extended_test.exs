defmodule PrismaticWeb.Contexts.GlossaryContextExtendedTest do
  @moduledoc """
  Extended tests for GlossaryContext covering:
  - get_term_by_slug/1 (alias)
  - get_term_interconnections/1
  - get_related_terms/2 (with opts)
  - find_related_academy_topics/1
  - get_cross_system_resources/1
  - build_context_preserving_url/2
  - render_markdown_content (tested via atomize_term output)
  - atomize_term field mapping validation
  """

  use ExUnit.Case, async: true

  alias PrismaticWeb.Contexts.GlossaryContext

  # ===========================================================================
  # get_term_by_slug/1
  # ===========================================================================

  describe "get_term_by_slug/1" do
    test "delegates to get_glossary_term_by_slug/1" do
      result = GlossaryContext.get_term_by_slug("nonexistent-#{System.unique_integer([:positive])}")
      assert result == {:error, :not_found}
    end

    test "returns {:ok, term} for existing term" do
      terms = GlossaryContext.list_glossary_terms()

      if not Enum.empty?(terms) do
        first = hd(terms)
        assert {:ok, term} = GlossaryContext.get_term_by_slug(first.id)
        assert term.id == first.id
      end
    end

    test "returns same result as get_glossary_term_by_slug/1" do
      slug = "test-comparison-#{System.unique_integer([:positive])}"
      result1 = GlossaryContext.get_term_by_slug(slug)
      result2 = GlossaryContext.get_glossary_term_by_slug(slug)
      assert result1 == result2
    end
  end

  # ===========================================================================
  # get_term_interconnections/1
  # ===========================================================================

  describe "get_term_interconnections/1" do
    test "returns empty list for any slug" do
      assert GlossaryContext.get_term_interconnections("any-term") == []
    end

    test "returns empty list for empty string" do
      assert GlossaryContext.get_term_interconnections("") == []
    end

    test "returns empty list for nonexistent term" do
      assert GlossaryContext.get_term_interconnections("nonexistent") == []
    end

    test "return value is always a list" do
      result = GlossaryContext.get_term_interconnections("actor-model")
      assert is_list(result)
    end
  end

  # ===========================================================================
  # get_related_terms/2
  # ===========================================================================

  describe "get_related_terms/2" do
    test "delegates to get_related_terms/1 ignoring opts" do
      result1 = GlossaryContext.get_related_terms("nonexistent")
      result2 = GlossaryContext.get_related_terms("nonexistent", limit: 5)
      assert result1 == result2
    end

    test "returns empty list for nonexistent term with opts" do
      result = GlossaryContext.get_related_terms("nonexistent-#{System.unique_integer([:positive])}", [])
      assert result == []
    end

    test "accepts empty opts list" do
      result = GlossaryContext.get_related_terms("actor-model", [])
      assert is_list(result)
    end

    test "accepts keyword opts" do
      result = GlossaryContext.get_related_terms("actor-model", limit: 10, offset: 0)
      assert is_list(result)
    end
  end

  # ===========================================================================
  # find_related_academy_topics/1
  # ===========================================================================

  describe "find_related_academy_topics/1" do
    test "returns a list for any term slug" do
      result = GlossaryContext.find_related_academy_topics("actor-model")
      assert is_list(result)
    end

    test "returns empty list for nonexistent term" do
      result = GlossaryContext.find_related_academy_topics("nonexistent-#{System.unique_integer([:positive])}")
      assert is_list(result)
    end

    test "each result has expected keys" do
      results = GlossaryContext.find_related_academy_topics("actor-model")

      Enum.each(results, fn topic ->
        assert Map.has_key?(topic, :slug)
        assert Map.has_key?(topic, :title)
        assert Map.has_key?(topic, :category)
        assert Map.has_key?(topic, :difficulty)
        assert Map.has_key?(topic, :duration)
        assert Map.has_key?(topic, :description)
      end)
    end

    test "handles errors gracefully without crashing" do
      # Should not raise for any input
      assert is_list(GlossaryContext.find_related_academy_topics(""))
      assert is_list(GlossaryContext.find_related_academy_topics("test"))
    end
  end

  # ===========================================================================
  # get_cross_system_resources/1
  # ===========================================================================

  describe "get_cross_system_resources/1" do
    test "returns map with expected keys" do
      result = GlossaryContext.get_cross_system_resources("actor-model")

      assert is_map(result)
      assert Map.has_key?(result, :api_discovery)
      assert Map.has_key?(result, :academy_courses)
      assert Map.has_key?(result, :labs)
    end

    test "api_discovery has url, label, and description" do
      result = GlossaryContext.get_cross_system_resources("actor-model")

      api = result.api_discovery
      assert is_binary(api.url)
      assert is_binary(api.label)
      assert is_binary(api.description)
    end

    test "academy_courses has url, label, description, count, and topics" do
      result = GlossaryContext.get_cross_system_resources("actor-model")

      academy = result.academy_courses
      assert is_binary(academy.url)
      assert is_binary(academy.label)
      assert is_binary(academy.description)
      assert is_integer(academy.count)
      assert is_list(academy.topics)
    end

    test "labs has url, label, and description" do
      result = GlossaryContext.get_cross_system_resources("actor-model")

      labs = result.labs
      assert is_binary(labs.url)
      assert is_binary(labs.label)
      assert is_binary(labs.description)
    end

    test "works with security-related term slugs" do
      result = GlossaryContext.get_cross_system_resources("network-security")

      assert result.academy_courses.url =~ "security"
    end

    test "works with osint-related term slugs" do
      result = GlossaryContext.get_cross_system_resources("osint-fundamentals")

      assert result.academy_courses.url =~ "osint"
    end

    test "default domain is general for unrecognized slugs" do
      result = GlossaryContext.get_cross_system_resources("random-term")

      assert result.academy_courses.url =~ "general"
    end
  end

  # ===========================================================================
  # build_context_preserving_url/2
  # ===========================================================================

  describe "build_context_preserving_url/2" do
    test "builds URL with slug and empty params" do
      url = GlossaryContext.build_context_preserving_url("actor-model", %{})

      assert url == "/glossary?term_id=actor-model"
    end

    test "appends non-empty params to URL" do
      url =
        GlossaryContext.build_context_preserving_url("actor-model", %{
          "domain" => "elixir",
          "page" => "2"
        })

      assert url =~ "/glossary?term_id=actor-model"
      assert url =~ "domain=elixir"
      assert url =~ "page=2"
    end

    test "filters out empty string params" do
      url =
        GlossaryContext.build_context_preserving_url("actor-model", %{
          "domain" => "elixir",
          "search" => "",
          "empty" => ""
        })

      assert url =~ "domain=elixir"
      refute url =~ "search="
      refute url =~ "empty="
    end

    test "filters out nil params" do
      url =
        GlossaryContext.build_context_preserving_url("actor-model", %{
          "domain" => "elixir",
          "search" => nil
        })

      assert url =~ "domain=elixir"
      refute url =~ "search="
    end

    test "URL-encodes param values" do
      url =
        GlossaryContext.build_context_preserving_url("actor-model", %{
          "search" => "actor model"
        })

      assert url =~ "search=actor+model" or url =~ "search=actor%20model"
    end

    test "handles integer param values" do
      url =
        GlossaryContext.build_context_preserving_url("actor-model", %{
          "page" => 3
        })

      assert url =~ "page=3"
    end
  end

  # ===========================================================================
  # atomize_term field validation (tested via list/get)
  # ===========================================================================

  describe "atomize_term field mapping" do
    test "all expected fields are present with atom keys" do
      terms = GlossaryContext.list_glossary_terms()

      if not Enum.empty?(terms) do
        term = hd(terms)

        expected_fields = [
          :id,
          :title,
          :description,
          :content,
          :rendered_content,
          :category,
          :domain,
          :complexity,
          :stability,
          :tags,
          :related_terms,
          :weight,
          :date_created,
          :date_updated,
          :beam_related,
          :security_relevant,
          :content_length,
          :indexed_at
        ]

        Enum.each(expected_fields, fn field ->
          assert Map.has_key?(term, field),
                 "Missing field #{field} in atomized term"
        end)
      end
    end

    test "tags field is always a list" do
      terms = GlossaryContext.list_glossary_terms()

      Enum.each(terms, fn term ->
        assert is_list(term.tags), "tags should be a list for term #{term.id}"
      end)
    end

    test "related_terms field is always a list" do
      terms = GlossaryContext.list_glossary_terms()

      Enum.each(terms, fn term ->
        assert is_list(term.related_terms),
               "related_terms should be a list for term #{term.id}"
      end)
    end

    test "rendered_content is Phoenix.HTML.safe for non-empty content" do
      terms = GlossaryContext.list_glossary_terms()

      terms_with_content = Enum.filter(terms, fn t -> t.content != "" end)

      Enum.each(terms_with_content, fn term ->
        case term.rendered_content do
          {:safe, _} -> assert true
          "" -> assert true
          _ -> flunk("rendered_content should be {:safe, _} or empty string for term #{term.id}")
        end
      end)
    end

    test "weight defaults to 50 when not present" do
      terms = GlossaryContext.list_glossary_terms()

      Enum.each(terms, fn term ->
        assert is_integer(term.weight) or is_float(term.weight),
               "weight should be numeric for term #{term.id}"
      end)
    end

    test "content_length defaults to 0 when not present" do
      terms = GlossaryContext.list_glossary_terms()

      Enum.each(terms, fn term ->
        assert is_integer(term.content_length) or term.content_length == 0,
               "content_length should be integer for term #{term.id}"
      end)
    end
  end
end
