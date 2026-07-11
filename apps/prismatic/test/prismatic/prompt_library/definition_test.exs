defmodule Prismatic.PromptLibrary.DefinitionTest do
  use ExUnit.Case, async: true

  alias Prismatic.PromptLibrary.Definition

  defp valid_attrs(overrides \\ %{}) do
    Map.merge(
      %{
        slug: "entity-extraction.v1",
        name: "Entity Extraction",
        category: "osint",
        tags: ["extraction", "osint"]
      },
      overrides
    )
  end

  defp errors_on(changeset) do
    Ecto.Changeset.traverse_errors(changeset, fn {msg, _opts} -> msg end)
  end

  describe "changeset/2 required + defaults" do
    test "valid with minimal required fields" do
      cs = Definition.changeset(%Definition{}, valid_attrs())
      assert cs.valid?
    end

    test "requires slug, name, category" do
      cs = Definition.changeset(%Definition{}, %{})
      refute cs.valid?
      errs = errors_on(cs)
      assert Map.has_key?(errs, :slug)
      assert Map.has_key?(errs, :name)
      assert Map.has_key?(errs, :category)
    end
  end

  describe "changeset/2 slug format" do
    test "accepts lowercase alphanumerics with hyphen/underscore/dot" do
      for slug <- ["abc", "a-b_c.d", "v1.2.3", "osint_report-2026"] do
        cs = Definition.changeset(%Definition{}, valid_attrs(%{slug: slug}))
        assert cs.valid?, "expected #{inspect(slug)} to be valid"
      end
    end

    test "rejects uppercase, spaces, and other symbols" do
      for slug <- ["ABC", "a b", "a/b", "café", "a!b"] do
        cs = Definition.changeset(%Definition{}, valid_attrs(%{slug: slug}))
        refute cs.valid?, "expected #{inspect(slug)} to be invalid"
        assert Map.has_key?(errors_on(cs), :slug)
      end
    end
  end

  describe "changeset/2 status and visibility inclusion" do
    test "accepts all valid statuses" do
      for status <- Definition.statuses() do
        cs = Definition.changeset(%Definition{}, valid_attrs(%{status: status}))
        assert cs.valid?, "status #{status} should be valid"
      end
    end

    test "rejects unknown status" do
      cs = Definition.changeset(%Definition{}, valid_attrs(%{status: "pending"}))
      refute cs.valid?
      assert Map.has_key?(errors_on(cs), :status)
    end

    test "accepts all valid visibilities" do
      for vis <- Definition.visibilities() do
        cs = Definition.changeset(%Definition{}, valid_attrs(%{visibility: vis}))
        assert cs.valid?, "visibility #{vis} should be valid"
      end
    end

    test "rejects unknown visibility" do
      cs = Definition.changeset(%Definition{}, valid_attrs(%{visibility: "public"}))
      refute cs.valid?
      assert Map.has_key?(errors_on(cs), :visibility)
    end
  end

  describe "changeset/2 tags validation" do
    test "rejects non-string tag members" do
      cs = Definition.changeset(%Definition{}, valid_attrs(%{tags: ["ok", 123]}))
      refute cs.valid?
      assert Map.has_key?(errors_on(cs), :tags)
    end

    test "defaults to empty list when omitted" do
      cs = Definition.changeset(%Definition{}, valid_attrs())
      assert Ecto.Changeset.apply_changes(cs).tags == ["extraction", "osint"]

      base = %{slug: "s", name: "n", category: "c"}
      cs2 = Definition.changeset(%Definition{}, base)
      assert Ecto.Changeset.apply_changes(cs2).tags == []
    end
  end

  describe "status_transition_changeset/2" do
    test "accepts legal transitions" do
      legal = [
        {"draft", "active"},
        {"active", "deprecated"},
        {"active", "archived"},
        {"deprecated", "archived"}
      ]

      for {from, to} <- legal do
        cs =
          Definition.status_transition_changeset(%Definition{status: from}, %{status: to})

        assert cs.valid?, "expected #{from} -> #{to} to be legal"
      end
    end

    test "rejects illegal transitions" do
      illegal = [
        {"draft", "archived"},
        {"draft", "deprecated"},
        {"active", "draft"},
        {"deprecated", "active"},
        {"archived", "active"},
        {"archived", "draft"}
      ]

      for {from, to} <- illegal do
        cs =
          Definition.status_transition_changeset(%Definition{status: from}, %{status: to})

        refute cs.valid?, "expected #{from} -> #{to} to be illegal"
        assert Map.has_key?(errors_on(cs), :status)
      end
    end

    test "rejects a no-op self transition" do
      cs =
        Definition.status_transition_changeset(%Definition{status: "active"}, %{status: "active"})

      refute cs.valid?
    end

    test "rejects unknown target status" do
      cs = Definition.status_transition_changeset(%Definition{status: "draft"}, %{status: "nope"})
      refute cs.valid?
      assert Map.has_key?(errors_on(cs), :status)
    end
  end
end
