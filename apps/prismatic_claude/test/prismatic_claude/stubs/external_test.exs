defmodule PrismaticClaude.Stubs.ExternalTest do
  use ExUnit.Case
  test "external stub module exists" do
    assert Code.ensure_loaded?(PrismaticClaude.Stubs.External)
  end
end
