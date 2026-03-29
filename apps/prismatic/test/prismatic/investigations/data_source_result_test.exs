defmodule Prismatic.Investigations.DataSourceResultTest do
  use ExUnit.Case, async: true

  test "module loaded" do
    assert Code.ensure_loaded?(Prismatic.Investigations.DataSourceResult)
  end
end
