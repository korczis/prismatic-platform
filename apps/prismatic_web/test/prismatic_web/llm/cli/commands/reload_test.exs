defmodule PrismaticWeb.LLM.CLI.Commands.ReloadTest do
  use ExUnit.Case, async: true

  test "module loaded" do
    assert Code.ensure_loaded?(PrismaticWeb.LLM.CLI.Commands.Reload)
  end
end
