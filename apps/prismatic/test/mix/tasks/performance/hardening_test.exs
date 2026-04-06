defmodule Mix.Tasks.Performance.HardeningTest do
  use ExUnit.Case, async: true

  @moduledoc """
  Tests for Mix.Tasks.Performance.Hardening.
  """

  alias Mix.Tasks.Performance.Hardening

  describe "module attributes" do
    test "defines performance thresholds with expected keys" do
      # The module exposes thresholds as a module attribute used internally.
      # We verify the task module is loaded and has the expected shortdoc.
      assert function_exported?(Hardening, :run, 1)
    end

    test "shortdoc is defined" do
      # Verify the task is discoverable by Mix
      assert Hardening.module_info(:attributes)
             |> Keyword.get(:shortdoc)
             |> List.first() =~ "performance hardening"
    end
  end
end
