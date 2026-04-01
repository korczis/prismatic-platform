defmodule PrismaticWeb.LLM.ProviderDetectorTest do
  use ExUnit.Case, async: true

  test "module loaded" do
    assert Code.ensure_loaded?(PrismaticWeb.LLM.ProviderDetector)
  end
end
