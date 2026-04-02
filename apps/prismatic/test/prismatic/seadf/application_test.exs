defmodule Prismatic.SEADF.ApplicationTest do
  @moduledoc """
  Tests for Prismatic.SEADF.Application - SEADF framework supervisor.

  Tests child_spec generation, configuration loading, and
  supervisor structure without starting the full supervision tree.
  """

  use ExUnit.Case, async: true

  alias Prismatic.SEADF.Application, as: SeadfApp

  describe "child_spec/1" do
    test "returns valid child_spec" do
      spec = SeadfApp.child_spec([])

      assert spec.id == Prismatic.SEADF.Application
      assert spec.type == :supervisor
      assert spec.restart == :permanent
      assert spec.shutdown == :infinity
      assert is_tuple(spec.start)

      {module, function, _args} = spec.start
      assert module == Prismatic.SEADF.Application
      assert function == :start
    end

    test "child_spec passes opts through" do
      opts = [scan_interval: 60_000]
      spec = SeadfApp.child_spec(opts)

      {_module, _function, args} = spec.start
      assert args == [:normal, opts]
    end
  end

  describe "stop/1" do
    test "returns :ok" do
      assert :ok = SeadfApp.stop(:any_state)
    end
  end
end
