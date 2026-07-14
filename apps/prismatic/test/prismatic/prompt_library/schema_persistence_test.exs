defmodule Prismatic.PromptLibrary.SchemaPersistenceTest do
  @moduledoc """
  DB-backed tests for the canonical Prompt Library schemas: unique constraints,
  and cascade delete of versions when their definition is removed.
  """
  use Prismatic.DataCase, async: true

  alias Prismatic.PromptLibrary.Definition
  alias Prismatic.PromptLibrary.Version

  defp definition_attrs(overrides) do
    Map.merge(
      %{
        slug: "persist-#{System.unique_integer([:positive])}",
        name: "Persist Test",
        category: "test",
        tenant_id: "tenant-a"
      },
      overrides
    )
  end

  defp insert_definition!(overrides \\ %{}) do
    %Definition{}
    |> Definition.changeset(definition_attrs(overrides))
    |> Repo.insert!()
  end

  defp insert_version!(definition, overrides \\ %{}) do
    attrs =
      Map.merge(
        %{
          prompt_definition_id: definition.id,
          version: "1.0.0",
          user_template: "Hello {{name}}"
        },
        overrides
      )

    %Version{}
    |> Version.changeset(attrs)
    |> Repo.insert!()
  end

  test "inserting two definitions with the same slug + tenant violates unique constraint" do
    _first = insert_definition!(%{slug: "dup-slug", tenant_id: "tenant-x"})

    {:error, changeset} =
      %Definition{}
      |> Definition.changeset(definition_attrs(%{slug: "dup-slug", tenant_id: "tenant-x"}))
      |> Repo.insert()

    refute changeset.valid?

    assert Keyword.has_key?(changeset.errors, :tenant_id) or
             Keyword.has_key?(changeset.errors, :slug)
  end

  test "same slug under a different tenant is allowed" do
    _first = insert_definition!(%{slug: "shared-slug", tenant_id: "tenant-1"})

    assert {:ok, _second} =
             %Definition{}
             |> Definition.changeset(
               definition_attrs(%{slug: "shared-slug", tenant_id: "tenant-2"})
             )
             |> Repo.insert()
  end

  test "inserting two versions with the same (definition, version) violates unique constraint" do
    definition = insert_definition!()
    _v1 = insert_version!(definition, %{version: "1.0.0"})

    {:error, changeset} =
      %Version{}
      |> Version.changeset(%{
        prompt_definition_id: definition.id,
        version: "1.0.0",
        user_template: "second"
      })
      |> Repo.insert()

    refute changeset.valid?
    assert Keyword.has_key?(changeset.errors, :prompt_definition_id)
  end

  test "different version strings under the same definition are allowed" do
    definition = insert_definition!()
    _v1 = insert_version!(definition, %{version: "1.0.0"})

    assert {:ok, _v2} =
             %Version{}
             |> Version.changeset(%{
               prompt_definition_id: definition.id,
               version: "1.1.0",
               user_template: "next"
             })
             |> Repo.insert()
  end

  test "deleting a definition cascades to delete its versions" do
    definition = insert_definition!()
    v1 = insert_version!(definition, %{version: "1.0.0"})
    v2 = insert_version!(definition, %{version: "2.0.0"})

    assert Repo.get(Version, v1.id)
    assert Repo.get(Version, v2.id)

    Repo.delete!(definition)

    refute Repo.get(Version, v1.id)
    refute Repo.get(Version, v2.id)
    refute Repo.get(Definition, definition.id)
  end

  test "default_version_id can point at a version (circular FK works)" do
    definition = insert_definition!()
    version = insert_version!(definition)

    updated =
      definition
      |> Definition.changeset(%{default_version_id: version.id})
      |> Repo.update!()

    assert updated.default_version_id == version.id
  end
end
