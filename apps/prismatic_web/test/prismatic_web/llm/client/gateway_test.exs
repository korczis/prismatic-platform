defmodule PrismaticWeb.LLM.Client.GatewayTest do
  use ExUnit.Case, async: true

  test "module loaded" do
    assert Code.ensure_loaded?(PrismaticWeb.LLM.Client.Gateway)
  end
end
