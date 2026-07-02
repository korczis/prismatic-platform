defmodule PrismaticDd.RE.Schemas.AbsorptionModelTest do
  @moduledoc """
  Changeset + schema-shape tests for `PrismaticDd.RE.Schemas.AbsorptionModel`.

  Pure (no repo): exercises required fields, scenario enum, non-negative number
  guards, and `__schema__` introspection.
  """

  use ExUnit.Case, async: true

  alias PrismaticDd.RE.Schemas.AbsorptionModel

  @project_id "11111111-1111-1111-1111-111111111111"

  describe "changeset/2 — validity" do
    test "valid with required project_id + scenario" do
      cs =
        AbsorptionModel.changeset(%AbsorptionModel{}, %{
          project_id: @project_id,
          scenario: :base,
          monthly_absorption: 10.0,
          months_of_inventory: 12.0,
          annual_absorption: 120.0
        })

      assert cs.valid?
    end

    test "missing required fields ⇒ invalid" do
      cs = AbsorptionModel.changeset(%AbsorptionModel{}, %{})
      refute cs.valid?
      assert %{project_id: ["can't be blank"], scenario: ["can't be blank"]} = errors_on(cs)
    end

    test "negative absorption ⇒ invalid" do
      cs =
        AbsorptionModel.changeset(%AbsorptionModel{}, %{
          project_id: @project_id,
          scenario: :base,
          monthly_absorption: -1.0
        })

      refute cs.valid?
      assert Keyword.has_key?(cs.errors, :monthly_absorption)
    end

    test "unknown scenario ⇒ invalid" do
      cs =
        AbsorptionModel.changeset(%AbsorptionModel{}, %{project_id: @project_id, scenario: :unknown})

      refute cs.valid?
      assert Keyword.has_key?(cs.errors, :scenario)
    end
  end

  describe "introspection" do
    test "scenarios/0 are the six market scenarios" do
      assert Enum.sort(AbsorptionModel.scenarios()) ==
               Enum.sort([:bull, :base, :bear, :stress, :crisis, :recovery])
    end

    test "__schema__ fields + source table" do
      assert AbsorptionModel.__schema__(:source) == "re_absorption_models"
      fields = AbsorptionModel.__schema__(:fields)
      assert :scenario in fields
      assert :monthly_absorption in fields
      assert :project_id in fields
    end
  end

  defp errors_on(changeset) do
    Ecto.Changeset.traverse_errors(changeset, fn {msg, opts} ->
      Regex.replace(~r"%{(\w+)}", msg, fn _, key ->
        opts |> Keyword.get(String.to_existing_atom(key), key) |> to_string()
      end)
    end)
  end
end
