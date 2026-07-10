defmodule Prismatic.ApplicationTestEnvGuardTest do
  use ExUnit.Case, async: true

  test "Application.get_env(:prismatic, :env) returns :test in test env" do
    assert Application.get_env(:prismatic, :env) == :test
  end
end
