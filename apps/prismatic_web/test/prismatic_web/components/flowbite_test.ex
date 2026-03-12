defmodule PrismaticWeb.Components.FlowbiteModuleTest do
  @moduledoc """
  Module structure validation for Flowbite facade.
  Comprehensive tests are in flowbite_test.exs.
  """

  use ExUnit.Case, async: true

  alias PrismaticWeb.Components.Flowbite

  describe "module structure" do
    test "module is loaded and compiled" do
      assert Code.ensure_compiled(Flowbite) == {:module, Flowbite}
    end
  end
end
