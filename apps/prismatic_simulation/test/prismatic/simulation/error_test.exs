defmodule Prismatic.Simulation.ErrorTest do
  use ExUnit.Case, async: true

  alias Prismatic.Simulation.Error

  describe "new/3" do
    test "carries type, message and context" do
      err = Error.new(:stale_sequence, "sequence mismatch", %{expected: 42, actual: 44})

      assert err.type == :stale_sequence
      assert err.message == "sequence mismatch"
      assert err.context == %{expected: 42, actual: 44}
    end

    test "context defaults to an empty map rather than nil" do
      # Callers pattern-match and Map.get/2 on context; nil would make every
      # diagnostic read site a crash risk.
      assert Error.new(:scenario_error, "boom").context == %{}
    end

    test "rejects a non-atom type, a non-binary message, or a non-map context" do
      assert_raise FunctionClauseError, fn -> Error.new("stale_sequence", "m") end
      assert_raise FunctionClauseError, fn -> Error.new(:stale_sequence, :not_a_string) end
      assert_raise FunctionClauseError, fn -> Error.new(:stale_sequence, "m", a: 1) end
    end
  end

  describe "wrap/3" do
    test "returns an {:error, t} tuple with the same content as new/3" do
      assert {:error, %Error{} = wrapped} =
               Error.wrap(:duplicate_command, "already seen", %{command_id: "c1"})

      assert wrapped == Error.new(:duplicate_command, "already seen", %{command_id: "c1"})
    end

    test "context defaults to an empty map" do
      assert {:error, %Error{context: %{}}} = Error.wrap(:persistence_failure, "down")
    end
  end

  describe "enforced keys" do
    test "type and message cannot be omitted" do
      assert_raise ArgumentError, fn ->
        struct!(Error, %{type: :scenario_error})
      end

      assert_raise ArgumentError, fn ->
        struct!(Error, %{message: "no type"})
      end
    end
  end

  # The taxonomy is a published contract: the kernel promises never to return an
  # ambiguous {:error, :invalid}. These are the types other modules construct,
  # so a rename has to be a deliberate, visible change.
  describe "error taxonomy" do
    test "the types the kernel actually raises are all constructible" do
      for type <- [
            :invalid_command,
            :unauthorized_command,
            :stale_sequence,
            :duplicate_command,
            :invalid_simulation,
            :invalid_transition,
            :decision_failed,
            :event_application_failed,
            :invalid_rng_state,
            :scenario_error
          ] do
        assert %Error{type: ^type} = Error.new(type, "m")
      end
    end
  end
end
