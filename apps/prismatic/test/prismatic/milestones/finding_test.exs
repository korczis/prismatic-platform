defmodule Prismatic.Milestones.FindingTest do
  use ExUnit.Case, async: true

  alias Prismatic.Milestones.Finding

  doctest Finding

  test "every code has a severity and a description" do
    for {code, {severity, description}} <- Finding.codes() do
      assert severity in [:error, :warning, :info], "#{code} has an unknown severity"
      assert is_binary(description) and description != "", "#{code} has no description"
    end
  end

  test "new/4 refuses unknown codes at compile-time contract level" do
    assert_raise FunctionClauseError, fn -> Finding.new(:made_up_code, "p", "m") end
  end

  test "errors/1, warnings/1 and to_map/1" do
    findings = [
      Finding.new(:dag_cycle, "issues", "cycle"),
      Finding.new(:unresolved_decision, "decisions.D-1", "proposed"),
      Finding.new(:superseded_dependency, "issues.a", "redirected")
    ]

    assert Enum.map(Finding.errors(findings), & &1.code) == [:dag_cycle]
    assert Enum.map(Finding.warnings(findings), & &1.code) == [:unresolved_decision]

    assert Finding.to_map(hd(findings)) == %{
             code: "DAG_CYCLE",
             severity: :error,
             path: "issues",
             message: "cycle",
             data: %{}
           }

    assert Finding.label(:missing_final_validation) == "MISSING_FINAL_VALIDATION"
  end
end
