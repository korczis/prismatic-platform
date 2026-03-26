defmodule PrismaticWeb.Commands.AiadLoaderTest do
  @moduledoc false
  use ExUnit.Case, async: true

  describe "module" do
    test "module exists and is loaded" do
      assert Code.ensure_loaded?(PrismaticWeb.Commands.AiadLoader)
    end
  end
end
