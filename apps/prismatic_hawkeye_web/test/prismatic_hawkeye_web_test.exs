defmodule PrismaticHawkeyeWebTest do
  use ExUnit.Case
  doctest PrismaticHawkeyeWeb

  describe "PrismaticHawkeyeWeb module" do
    test "application module exists" do
      assert is_atom(PrismaticHawkeyeWeb)
    end

    test "defines static_paths/0" do
      assert is_list(PrismaticHawkeyeWeb.static_paths())
    end
  end

  describe "implemented modules" do
    test "endpoint module exists" do
      assert is_atom(PrismaticHawkeyeWeb.Endpoint)
    end

    test "router module exists" do
      assert is_atom(PrismaticHawkeyeWeb.Router)
    end

    test "core components placeholder provides info" do
      info = PrismaticHawkeyeWeb.CoreComponents.placeholder_info()
      assert info.status == :placeholder
      assert is_list(info.future_components)
    end

    test "layouts module exists" do
      assert is_atom(PrismaticHawkeyeWeb.Layouts)
    end
  end
end
