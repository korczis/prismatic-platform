defmodule Prismatic.Mycelium.Living.FormalLayerHonestVerificationTest do
  @moduledoc """
  Regression coverage for ADR-0111 decision 5 on the mycelial formal layer.

  `perform_combined_analysis/2` guarded its Lean4 and Prolog work with
  `if state.lean4_available or true` and `if state.prolog_available or true`.
  The `or true` made both guards vacuous, so every invariant reported `:holds`
  and every constraint `:satisfied` whether or not a checker existed — and none
  does. `determine_overall_status/3` then reported `:verified`, which was
  reachable without a single check having run.

  This layer is genuinely supervised: `Living.Supervisor` is an unconditional
  child of `Mycelium.Supervisor`, itself unconditional under
  `ConsciousnessSupervisor`, so the result reaches a LiveView and a REST
  endpoint on every normal boot.
  """
  use ExUnit.Case, async: false

  alias Prismatic.Mycelium.Living.FormalLayer

  setup do
    case Process.whereis(FormalLayer) do
      nil -> start_supervised!(FormalLayer)
      _pid -> :ok
    end

    :ok
  end

  describe "formal analysis with no checker wired" do
    test "does not claim verification it did not perform" do
      {:ok, analysis} = FormalLayer.formal_analysis(%{generation: 1, fitness: 0.5})

      refute analysis.overall_status == :verified,
             "nothing checked the invariants or constraints, so :verified is a claim " <>
               "the layer cannot support"

      assert analysis.overall_status in [:unverified, :violated]
    end

    test "reports unchecked invariants and constraints as unchecked" do
      {:ok, analysis} = FormalLayer.formal_analysis(%{generation: 1, fitness: 0.5})

      for {_inv, result} <- analysis.invariant_verification do
        assert result == :not_checked,
               "an invariant with no checker must not report :holds"
      end

      for {_c, result} <- analysis.constraint_satisfaction do
        assert result == :not_checked,
               "a constraint with no checker must not report :satisfied"
      end
    end

    test "still evaluates the properties it genuinely implements" do
      # verify_property_holds/3 does inspect the target state for the properties
      # it knows; removing the fabrications must not cost that real coverage.
      assert {:ok, :holds} = FormalLayer.verify_property(:non_empty, %{a: 1})
      assert {:ok, :violated} = FormalLayer.verify_property(:non_empty, %{})
      assert {:ok, :holds} = FormalLayer.verify_property(:has_generation, %{generation: 3})
      assert {:ok, :violated} = FormalLayer.verify_property(:has_generation, %{})
    end

    test "an unrecognised property is unknown rather than holding" do
      assert {:ok, :unknown} = FormalLayer.verify_property(:no_such_property, %{a: 1})
    end
  end

  describe "source-level guarantees" do
    # Prose stripped: the comments here necessarily quote the construct they
    # describe, so grepping the raw file would match its own documentation.
    @source "lib/prismatic/mycelium/living/formal_layer.ex"
            |> File.read!()
            |> String.replace(~r/@moduledoc\s+"""\n.*?\n\s*"""/s, "")
            |> String.split("\n")
            |> Enum.reject(&String.starts_with?(String.trim_leading(&1), "#"))
            |> Enum.join("\n")

    test "no vacuous availability guard remains" do
      refute @source =~ "or true",
             "`if <flag> or true` is always true — the flag is decoration"
    end
  end
end
