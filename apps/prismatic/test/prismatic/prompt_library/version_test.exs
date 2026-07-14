defmodule Prismatic.PromptLibrary.VersionTest do
  use ExUnit.Case, async: true

  alias Prismatic.PromptLibrary.ContentHash
  alias Prismatic.PromptLibrary.Version

  defp valid_attrs(overrides \\ %{}) do
    Map.merge(
      %{
        prompt_definition_id: Ecto.UUID.generate(),
        version: "1.0.0",
        user_template: "Extract entities from {{text}}"
      },
      overrides
    )
  end

  defp errors_on(changeset) do
    Ecto.Changeset.traverse_errors(changeset, fn {msg, _opts} -> msg end)
  end

  describe "changeset/2 required fields" do
    test "valid with minimal draft fields" do
      cs = Version.changeset(%Version{}, valid_attrs())
      assert cs.valid?
    end

    test "requires prompt_definition_id, version, user_template" do
      cs = Version.changeset(%Version{}, %{})
      refute cs.valid?
      errs = errors_on(cs)
      assert Map.has_key?(errs, :prompt_definition_id)
      assert Map.has_key?(errs, :version)
      assert Map.has_key?(errs, :user_template)
    end
  end

  describe "changeset/2 variable_schema validation" do
    test "accepts every valid variable type" do
      schema =
        Version.variable_types()
        |> Enum.with_index()
        |> Map.new(fn {type, i} -> {"var_#{i}", %{"type" => type}} end)

      cs = Version.changeset(%Version{}, valid_attrs(%{variable_schema: schema}))
      assert cs.valid?, inspect(errors_on(cs))
    end

    test "accepts extra keys alongside the required type key" do
      schema = %{"name" => %{"type" => "string", "required" => true, "description" => "d"}}
      cs = Version.changeset(%Version{}, valid_attrs(%{variable_schema: schema}))
      assert cs.valid?
    end

    test "rejects an unknown variable type" do
      schema = %{"name" => %{"type" => "widget"}}
      cs = Version.changeset(%Version{}, valid_attrs(%{variable_schema: schema}))
      refute cs.valid?
      assert Map.has_key?(errors_on(cs), :variable_schema)
    end

    test "rejects a spec missing the type key" do
      schema = %{"name" => %{"required" => true}}
      cs = Version.changeset(%Version{}, valid_attrs(%{variable_schema: schema}))
      refute cs.valid?
      assert Map.has_key?(errors_on(cs), :variable_schema)
    end

    test "rejects a non-map spec value" do
      schema = %{"name" => "string"}
      cs = Version.changeset(%Version{}, valid_attrs(%{variable_schema: schema}))
      refute cs.valid?
      assert Map.has_key?(errors_on(cs), :variable_schema)
    end

    test "empty variable_schema is valid" do
      cs = Version.changeset(%Version{}, valid_attrs(%{variable_schema: %{}}))
      assert cs.valid?
    end
  end

  describe "publish_changeset/2" do
    test "is valid from draft and sets state/published_at/content_hash" do
      draft = %Version{
        state: "draft",
        user_template: "Hello {{name}}",
        variable_schema: %{"name" => %{"type" => "string"}},
        defaults: %{"name" => "world"},
        execution_defaults: %{"temperature" => 0}
      }

      cs = Version.publish_changeset(draft, %{published_by: "user-1"})
      assert cs.valid?

      published = Ecto.Changeset.apply_changes(cs)
      assert published.state == "published"
      assert %DateTime{} = published.published_at
      assert published.published_by == "user-1"
      assert published.content_hash == ContentHash.compute(draft)
    end

    test "content_hash matches independently computed hash of executable content" do
      draft = %Version{
        state: "draft",
        system_template: "sys",
        user_template: "u",
        output_contract: %{"type" => "json"}
      }

      cs = Version.publish_changeset(draft)
      published = Ecto.Changeset.apply_changes(cs)
      assert published.content_hash == ContentHash.compute(draft)
    end

    test "is invalid when already published" do
      already = %Version{state: "published", user_template: "x"}
      cs = Version.publish_changeset(already)
      refute cs.valid?
      assert Map.has_key?(errors_on(cs), :state)
    end

    test "is invalid when superseded" do
      superseded = %Version{state: "superseded", user_template: "x"}
      cs = Version.publish_changeset(superseded)
      refute cs.valid?
      assert Map.has_key?(errors_on(cs), :state)
    end

    test "publishing does not depend on changelog/examples (hash stable)" do
      draft = %Version{
        state: "draft",
        user_template: "u",
        changelog: "notes",
        examples: [%{"a" => 1}]
      }

      draft_no_meta = %Version{state: "draft", user_template: "u"}

      h1 =
        draft
        |> Version.publish_changeset()
        |> Ecto.Changeset.apply_changes()
        |> Map.get(:content_hash)

      h2 =
        draft_no_meta
        |> Version.publish_changeset()
        |> Ecto.Changeset.apply_changes()
        |> Map.get(:content_hash)

      assert h1 == h2
    end
  end
end
