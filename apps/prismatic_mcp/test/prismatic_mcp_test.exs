defmodule PrismaticMcpTest do
  use ExUnit.Case

  test "module is loaded" do
    assert Code.ensure_loaded?(PrismaticMcp)
  end

  test "moduledoc is present" do
    {:docs_v1, _, _, _, %{"en" => moduledoc}, _, _} = Code.fetch_docs(PrismaticMcp)
    assert moduledoc =~ "MCP"
    assert moduledoc =~ "Executor"
  end
end
