defmodule PrismaticDd.Schemas.CfoAssessmentTest do
  @moduledoc """
  TACH structural mirror — schema validations are covered indirectly via
  CfoDemoTest (changeset round-trips) and the CFO LiveView test suite
  (form submission + persist path).
  """

  use ExUnit.Case, async: true

  alias PrismaticDd.Schemas.CfoAssessment

  test "module loads" do
    assert Code.ensure_loaded?(CfoAssessment)
  end

  test "changeset rejects missing company_name" do
    changeset = CfoAssessment.changeset(%CfoAssessment{}, %{})
    refute changeset.valid?
    assert {:company_name, _} = List.keyfind(changeset.errors, :company_name, 0)
  end
end
