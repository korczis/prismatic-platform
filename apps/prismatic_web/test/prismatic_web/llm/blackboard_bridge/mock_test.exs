defmodule PrismaticWeb.LLM.BlackboardBridge.MockTest do
  use ExUnit.Case, async: true

  test "module loaded" do
    assert Code.ensure_loaded?(PrismaticWeb.LLM.BlackboardBridge.Mock)
  end
end
