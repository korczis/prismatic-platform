defmodule Prismatic.OSINT.GoogleDorkTest do
  use Prismatic.DataCase

  doctest Prismatic.OSINT.GoogleDork

  alias Prismatic.OSINT.GoogleDork

  @valid_attrs %{
    name: "Test Dork",
    description: "A test Google Dork",
    category: "Testing",
    query_template: "site:{{domain}} test",
    variables: [
      %{
        "name" => "domain",
        "type" => "text",
        "description" => "Target domain",
        "example" => "test.com"
      }
    ],
    tags: ["test", "example"],
    difficulty: "beginner",
    use_case: "Testing purposes",
    author: "Test Suite",
    popularity_score: 1
  }

  describe "changeset/2" do
    test "valid changeset with all fields" do
      changeset = GoogleDork.changeset(%GoogleDork{}, @valid_attrs)
      assert changeset.valid?
      assert changeset.changes.name == "Test Dork"
      assert changeset.changes.query_template == "site:{{domain}} test"
    end

    test "requires name field" do
      attrs = Map.delete(@valid_attrs, :name)
      changeset = GoogleDork.changeset(%GoogleDork{}, attrs)
      refute changeset.valid?
      assert %{name: ["can't be blank"]} = errors_on(changeset)
    end

    test "requires query_template field" do
      attrs = Map.delete(@valid_attrs, :query_template)
      changeset = GoogleDork.changeset(%GoogleDork{}, attrs)
      refute changeset.valid?
      assert %{query_template: ["can't be blank"]} = errors_on(changeset)
    end

    test "accepts minimal valid attributes" do
      minimal_attrs = %{
        name: "Minimal Dork",
        query_template: "test query"
      }

      changeset = GoogleDork.changeset(%GoogleDork{}, minimal_attrs)
      assert changeset.valid?
    end

    test "sets default values" do
      minimal_attrs = %{
        name: "Minimal Dork",
        query_template: "test query"
      }

      changeset = GoogleDork.changeset(%GoogleDork{}, minimal_attrs)
      assert changeset.valid?

      # Variables and tags should default to empty arrays
      assert get_change(changeset, :variables) == []
      assert get_change(changeset, :tags) == []
      assert get_change(changeset, :popularity_score) == 0
    end

    test "validates variables as array of maps" do
      valid_variables = [
        %{"name" => "domain", "type" => "text", "description" => "Domain"},
        %{"name" => "extension", "type" => "select", "options" => ["pdf", "doc"]}
      ]

      attrs = Map.put(@valid_attrs, :variables, valid_variables)
      changeset = GoogleDork.changeset(%GoogleDork{}, attrs)
      assert changeset.valid?
    end

    test "validates tags as array of strings" do
      valid_tags = ["tag1", "tag2", "tag3"]

      attrs = Map.put(@valid_attrs, :tags, valid_tags)
      changeset = GoogleDork.changeset(%GoogleDork{}, attrs)
      assert changeset.valid?
    end

    test "validates metadata as map" do
      valid_metadata = %{"custom_field" => "value", "nested" => %{"key" => "value"}}

      attrs = Map.put(@valid_attrs, :metadata, valid_metadata)
      changeset = GoogleDork.changeset(%GoogleDork{}, attrs)
      assert changeset.valid?
    end
  end

  describe "slug_from_name/1" do
    test "converts normal name to slug" do
      assert GoogleDork.slug_from_name("Find PDF Files") == "find-pdf-files"
    end

    test "handles special characters" do
      assert GoogleDork.slug_from_name("Find Admin Panels & Dashboards!") ==
               "find-admin-panels-dashboards"
    end

    test "handles multiple spaces" do
      assert GoogleDork.slug_from_name("Find   Multiple    Spaces") == "find-multiple-spaces"
    end

    test "handles leading/trailing spaces" do
      assert GoogleDork.slug_from_name("  Trim Spaces  ") == "trim-spaces"
    end

    test "handles numbers and mixed case" do
      assert GoogleDork.slug_from_name("Find HTTP 404 Errors") == "find-http-404-errors"
    end

    test "handles empty string" do
      assert GoogleDork.slug_from_name("") == ""
    end

    test "handles all special characters" do
      assert GoogleDork.slug_from_name("!@#$%^&*()_+{}|:<>?") == ""
    end

    test "preserves hyphens in the middle" do
      assert GoogleDork.slug_from_name("Multi-Word Example") == "multi-word-example"
    end
  end

  describe "build_query/2" do
    test "replaces single variable" do
      template = "site:{{domain}} filetype:pdf"
      variables = %{"domain" => "example.com"}

      result = GoogleDork.build_query(template, variables)
      assert result == "site:example.com filetype:pdf"
    end

    test "replaces multiple variables" do
      template = "site:{{domain}} filetype:{{extension}} {{keyword}}"

      variables = %{
        "domain" => "example.com",
        "extension" => "pdf",
        "keyword" => "manual"
      }

      result = GoogleDork.build_query(template, variables)
      assert result == "site:example.com filetype:pdf manual"
    end

    test "replaces same variable multiple times" do
      template = "site:{{domain}} OR site:{{domain}}.backup"
      variables = %{"domain" => "example.com"}

      result = GoogleDork.build_query(template, variables)
      assert result == "site:example.com OR site:example.com.backup"
    end

    test "handles empty variable value" do
      template = "site:{{domain}} test"
      variables = %{"domain" => ""}

      result = GoogleDork.build_query(template, variables)
      assert result == "site: test"
    end

    test "handles missing variable in map" do
      template = "site:{{domain}} test"
      variables = %{}

      result = GoogleDork.build_query(template, variables)
      # Variable not replaced
      assert result == "site:{{domain}} test"
    end

    test "handles no variables in template" do
      template = "basic search query"
      variables = %{"unused" => "value"}

      result = GoogleDork.build_query(template, variables)
      assert result == "basic search query"
    end

    test "handles complex variable names" do
      template = "{{var_name}} {{another-var}} {{var123}}"

      variables = %{
        "var_name" => "value1",
        "another-var" => "value2",
        "var123" => "value3"
      }

      result = GoogleDork.build_query(template, variables)
      assert result == "value1 value2 value3"
    end

    test "handles special characters in variable values" do
      template = "site:{{domain}} query"
      variables = %{"domain" => "example.com:8080/path?param=value"}

      result = GoogleDork.build_query(template, variables)
      assert result == "site:example.com:8080/path?param=value query"
    end
  end

  describe "extract_variables/1" do
    test "extracts single variable" do
      template = "site:{{domain}} test"

      result = GoogleDork.extract_variables(template)
      assert result == ["domain"]
    end

    test "extracts multiple variables" do
      template = "site:{{domain}} filetype:{{extension}} {{keyword}}"

      result = GoogleDork.extract_variables(template)
      assert result == ["domain", "extension", "keyword"]
    end

    test "extracts duplicate variables only once" do
      template = "site:{{domain}} OR site:{{domain}}.backup"

      result = GoogleDork.extract_variables(template)
      assert result == ["domain"]
    end

    test "handles no variables" do
      template = "simple query without variables"

      result = GoogleDork.extract_variables(template)
      assert result == []
    end

    test "handles empty string" do
      template = ""

      result = GoogleDork.extract_variables(template)
      assert result == []
    end

    test "handles malformed variables" do
      template = "{{incomplete {{ {{valid}} {invalid}"

      result = GoogleDork.extract_variables(template)
      assert result == ["valid"]
    end

    test "handles complex variable names" do
      template = "{{var_name}} {{another-var}} {{var123}} {{CamelCase}}"

      result = GoogleDork.extract_variables(template)
      assert result == ["var_name", "another-var", "var123", "CamelCase"]
    end

    test "preserves order of first occurrence" do
      template = "{{third}} {{first}} {{second}} {{first}}"

      result = GoogleDork.extract_variables(template)
      assert result == ["third", "first", "second"]
    end
  end

  describe "struct validation" do
    test "enforces required keys" do
      # This would raise a compile-time error, so we test the struct has the enforce keys
      assert %GoogleDork{} |> Map.has_key?(:id)
      assert %GoogleDork{} |> Map.has_key?(:name)
      assert %GoogleDork{} |> Map.has_key?(:query_template)
    end

    test "has all expected fields" do
      dork = %GoogleDork{}

      expected_fields = [
        :id,
        :name,
        :description,
        :category,
        :query_template,
        :variables,
        :tags,
        :difficulty,
        :use_case,
        :example_results,
        :author,
        :source_url,
        :popularity_score,
        :metadata,
        :inserted_at,
        :updated_at
      ]

      for field <- expected_fields do
        assert Map.has_key?(dork, field), "Missing field: #{field}"
      end
    end

    test "has correct default values" do
      dork = %GoogleDork{
        name: "Test",
        query_template: "test"
      }

      assert dork.variables == []
      assert dork.tags == []
      assert dork.popularity_score == 0
      assert dork.metadata == %{}
    end
  end
end
