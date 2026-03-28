defmodule PrismaticKernel.ProductConfigTest do
  use ExUnit.Case, async: true

  @moduletag :unit

  describe "module" do
    test "module exists and is loaded" do
      assert Code.ensure_loaded?(PrismaticKernel.ProductConfig)
    end
  end
end
