defmodule PrismaticPerimeterWeb.ApplicationPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticPerimeterWeb.Application.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.

  Note: start/2 and stop/1 are OTP callbacks that cannot be directly tested
  with random inputs because they require proper OTP supervision context.
  These tests validate application module properties without starting/stopping.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticPerimeterWeb.Application

  setup_all do
    # Ensure the Application module is loaded before tests
    Code.ensure_loaded!(PrismaticPerimeterWeb.Application)
    :ok
  end

  @tag :property
  property "Application module exports expected callbacks" do
    check all _ <- StreamData.constant(:ok) do
      # Verify OTP Application behavior callbacks exist
      assert function_exported?(PrismaticPerimeterWeb.Application, :start, 2)
      assert function_exported?(PrismaticPerimeterWeb.Application, :stop, 1)
    end
  end

  @tag :property
  property "stop/1 always returns :ok for any state" do
    check all state <- StreamData.term() do
      # stop/1 callback should always return :ok regardless of state
      result = Application.stop(state)
      assert result == :ok
    end
  end
end
