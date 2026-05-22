defmodule PrismaticEmbodimentTest do
  use ExUnit.Case

  describe "version/0" do
    test "returns semver string" do
      assert PrismaticEmbodiment.version() == "0.1.0"
    end
  end
end
