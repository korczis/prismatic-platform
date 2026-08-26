defmodule Prismatic.DevTest do
  use ExUnit.Case, async: true

  doctest Prismatic.Dev

  describe "substrate_version/0" do
    test "returns the stable contract version string" do
      assert Prismatic.Dev.substrate_version() == "1"
    end
  end
end
