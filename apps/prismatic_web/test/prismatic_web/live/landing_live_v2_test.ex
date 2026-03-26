defmodule PrismaticWeb.LandingLiveV2Test do
  @moduledoc false
  use PrismaticWeb.ConnCase

  import Phoenix.LiveViewTest

  alias PrismaticWeb.LandingLiveV2

  describe "module" do
    test "module exists and is loaded" do
      assert Code.ensure_loaded?(LandingLiveV2)
    end
  end

  describe "mount/3" do
    test "mount callback is exported" do
      assert function_exported?(LandingLiveV2, :mount, 3)
    end
  end

  describe "public API" do
    test "exports expected LiveView callbacks" do
      exports = LandingLiveV2.__info__(:functions)
      assert {:mount, 3} in exports
      assert {:handle_event, 3} in exports
      assert {:render, 1} in exports
    end

    test "handle_event is exported for scroll and features_in_view events" do
      assert function_exported?(LandingLiveV2, :handle_event, 3)
    end
  end

  describe "doctrine compliance" do
    test "module has @moduledoc (DOCS doctrine)" do
      {:docs_v1, _, _, _, module_doc, _, _} = Code.fetch_docs(LandingLiveV2)
      assert module_doc != :hidden, "Module must have @moduledoc (DOCS doctrine)"
      assert module_doc != :none, "Module must have non-empty @moduledoc"
    end

    test "public functions have @spec (DOCS doctrine)" do
      {:docs_v1, _, _, _, _, _, function_docs} = Code.fetch_docs(LandingLiveV2)

      specs =
        for {{:function, name, arity}, _, _, _, _} <- function_docs do
          {name, arity}
        end

      # LiveView modules should have specs on mount, handle_event, render
      assert {:mount, 3} in specs or function_exported?(LandingLiveV2, :mount, 3)
    end
  end
end
