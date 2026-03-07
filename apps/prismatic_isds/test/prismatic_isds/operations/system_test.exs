defmodule PrismaticIsds.Operations.SystemTest do
  use ExUnit.Case

  @moduletag :integration

  @tag :integration
  test "dummy_operation connects to czebox" do
    # Requires ISDS_USERNAME and ISDS_PASSWORD env vars
    if PrismaticIsds.configured?() do
      assert :ok = PrismaticIsds.ping()
    end
  end
end
