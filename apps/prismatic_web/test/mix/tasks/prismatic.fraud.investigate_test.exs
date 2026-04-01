defmodule Mix.Tasks.Prismatic.Fraud.InvestigateTest do
  use ExUnit.Case, async: true

  test "module loaded" do
    assert Code.ensure_loaded?(Mix.Tasks.Prismatic.Fraud.Investigate)
  end
end
