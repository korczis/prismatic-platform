defmodule PrismaticTelemetry.ApplicationPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticTelemetry.Application.

  Verifies that the Application module implements the required OTP callbacks.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  @tag :property
  property "Application module exports start/2" do
    check all _i <- StreamData.constant(1) do
      assert function_exported?(PrismaticTelemetry.Application, :start, 2)
    end
  end
end
