defmodule Prismatic.DueDiligence.SignalCollector.AdapterTest do
  @moduledoc """
  Behaviour contract tests for `Prismatic.DueDiligence.SignalCollector.Adapter`.

  Asserts the @callback exists at the expected arity and that the
  default SignalCollector module satisfies the contract.
  """

  use ExUnit.Case, async: true

  alias Prismatic.DueDiligence.SignalCollector
  alias Prismatic.DueDiligence.SignalCollector.Adapter

  describe "@behaviour Adapter" do
    test "declares collect/1 callback" do
      callbacks = Adapter.behaviour_info(:callbacks)
      assert {:collect, 1} in callbacks
    end

    test "default SignalCollector implements the behaviour" do
      Code.ensure_loaded!(SignalCollector)
      assert function_exported?(SignalCollector, :collect, 1)

      behaviours =
        SignalCollector.module_info(:attributes)
        |> Keyword.get_values(:behaviour)
        |> List.flatten()

      assert Adapter in behaviours
    end

    test "default SignalCollector returns the contract envelope" do
      ctx = %{
        run_id: "test-run-1",
        subject: "Acme",
        options: %{sources: [:internal]}
      }

      assert {:ok, %{signals: signals, sources: sources, flags: flags}} =
               SignalCollector.collect(ctx)

      assert is_list(signals)
      assert is_list(sources)
      assert is_list(flags)
    end
  end
end
