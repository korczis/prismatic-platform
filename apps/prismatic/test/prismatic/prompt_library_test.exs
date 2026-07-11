defmodule Prismatic.PromptLibraryTest do
  @moduledoc """
  Facade wiring tests for `Prismatic.PromptLibrary`.

  These prove the thin public facade delegates correctly to
  `Prismatic.PromptLibrary.Context` (the exhaustive behavioural coverage lives in
  `Prismatic.PromptLibrary.ContextTest`), plus the not-yet-wired stub contract of
  `execute/3` and `evaluate/3`.
  """
  use Prismatic.DataCase, async: true

  alias Prismatic.PromptLibrary
  alias Prismatic.PromptLibrary.Definition
  alias Prismatic.PromptLibrary.Error
  alias Prismatic.PromptLibrary.Evaluation.Case
  alias Prismatic.PromptLibrary.Evaluation.Run
  alias Prismatic.PromptLibrary.Execution.Result
  alias Prismatic.PromptLibrary.Version

  defp uniq, do: System.unique_integer([:positive])

  defp definition_attrs(overrides \\ %{}) do
    Map.merge(
      %{
        slug: "facade-#{uniq()}",
        name: "Facade Test Prompt",
        category: "test",
        tenant_id: "tenant-facade"
      },
      overrides
    )
  end

  describe "lifecycle delegation" do
    test "create_definition -> create_version -> publish -> get / get_version" do
      assert {:ok, %Definition{} = def} = PromptLibrary.create_definition(definition_attrs())

      assert {:ok, %Version{} = version} =
               PromptLibrary.create_version(def.id, %{
                 version: "1.0.0",
                 user_template: "Hi {{name}}",
                 variable_schema: %{"name" => %{"type" => "string"}}
               })

      assert {:ok, %Version{state: "published"} = published} =
               PromptLibrary.publish(def.id, version.version)

      assert {:ok, %Definition{}} = PromptLibrary.get(def.id)
      assert {:ok, ^published} = PromptLibrary.get_version(def.id, "default")
    end

    test "list / search delegate to the context" do
      tenant = "facade-list-#{uniq()}"

      {:ok, def} =
        PromptLibrary.create_definition(
          definition_attrs(%{tenant_id: tenant, category: tenant, name: "Alpha widget"})
        )

      assert {:ok, %{items: items}} = PromptLibrary.list(%{category: tenant})
      assert Enum.any?(items, &(&1.id == def.id))

      assert {:ok, %{items: [found]}} = PromptLibrary.search("widget", %{category: tenant})
      assert found.id == def.id
    end

    test "validate / render delegate to the context" do
      {:ok, def} = PromptLibrary.create_definition(definition_attrs())

      {:ok, version} =
        PromptLibrary.create_version(def.id, %{
          version: "1.0.0",
          user_template: "Hi {{name}}",
          variable_schema: %{"name" => %{"type" => "string"}}
        })

      {:ok, _published} = PromptLibrary.publish(def.id, version.version)

      assert {:ok, %{"name" => "Lin"}} = PromptLibrary.validate(def.id, %{"name" => "Lin"})
      assert {:ok, messages} = PromptLibrary.render(def.id, %{"name" => "Lin"})
      assert Enum.any?(messages, &(&1.role == :user and &1.content == "Hi Lin"))
    end

    test "deprecate / archive / rollback_default delegate to the context" do
      {:ok, active} = PromptLibrary.create_definition(definition_attrs(%{status: "active"}))
      assert {:ok, %Definition{status: "deprecated"}} = PromptLibrary.deprecate(active.id, "old")

      {:ok, active2} = PromptLibrary.create_definition(definition_attrs(%{status: "active"}))
      assert {:ok, %Definition{status: "archived"}} = PromptLibrary.archive(active2.id)

      {:ok, def} = PromptLibrary.create_definition(definition_attrs())
      {:ok, v} = PromptLibrary.create_version(def.id, %{version: "1.0.0", user_template: "x"})
      {:ok, published} = PromptLibrary.publish(def.id, v.version)
      assert {:ok, updated} = PromptLibrary.rollback_default(def.id, "1.0.0")
      assert updated.default_version_id == published.id
    end
  end

  describe "execute / evaluate delegation" do
    # A definition with a published version wired to the deterministic
    # MockAdapter (string-keyed execution_defaults, as from the JSONB column).
    defp wired_prompt! do
      {:ok, definition} = PromptLibrary.create_definition(definition_attrs())

      {:ok, version} =
        PromptLibrary.create_version(definition.id, %{
          version: "1.0.0",
          user_template: "Hi {{name}}",
          variable_schema: %{"name" => %{"type" => "string"}},
          execution_defaults: %{"provider" => "mock", "model" => "test-model"}
        })

      {:ok, _published} = PromptLibrary.publish(definition.id, version.version)
      definition
    end

    test "execute/3 delegates and runs against the mock provider" do
      definition = wired_prompt!()

      assert {:ok, %Result{provider: :mock, model: "test-model"} = result} =
               PromptLibrary.execute(definition.id, %{"name" => "Ada"})

      assert result.raw_text =~ "Hi Ada"
    end

    test "evaluate/3 delegates and returns a Summary" do
      definition = wired_prompt!()

      {:ok, evaluation_case} =
        Case.new(%{
          "id" => "c1",
          "variables" => %{"name" => "Ada"},
          "assertions" => [%{"type" => "contains", "substring" => "Ada"}]
        })

      assert {:ok, %Run.Summary{total: 1, passed: 1, failed: 0, errored: 0}} =
               PromptLibrary.evaluate(definition.id, [evaluation_case])
    end

    test "evaluate/3 with a non-list dataset_ref returns :evaluation_error" do
      definition = wired_prompt!()

      assert {:error, %Error{code: :evaluation_error}} =
               PromptLibrary.evaluate(definition.id, "not-a-list")
    end
  end
end
