defmodule PrismaticWeb.SdkPlaygroundLive.PerformanceTrackerTest do
  @moduledoc false
  use ExUnit.Case, async: true

  alias PrismaticWeb.SdkPlaygroundLive.PerformanceTracker

  describe "module" do
    test "module exists and is loaded" do
      assert Code.ensure_loaded?(PerformanceTracker)
    end
  end

  describe "public API" do
    test "exports expected functions" do
      exports = PerformanceTracker.__info__(:functions)
      assert {:start_link, 0} in exports or {:start_link, 1} in exports
      assert {:record_request, 4} in exports
      assert {:get_current_metrics, 0} in exports
      assert {:get_endpoint_metrics, 2} in exports
      assert {:list_endpoint_metrics, 0} in exports
      assert {:get_request_history, 0} in exports or {:get_request_history, 1} in exports
      assert {:export_metrics, 1} in exports
      assert {:reset_metrics, 0} in exports
    end

    test "is a GenServer" do
      behaviours =
        :attributes
        |> PerformanceTracker.__info__()
        |> Keyword.get_values(:behaviour)
        |> List.flatten()

      assert GenServer in behaviours
    end
  end

  describe "GenServer callbacks" do
    test "init/1 callback is defined" do
      assert function_exported?(PerformanceTracker, :init, 1)
    end

    test "handle_call/3 callback is defined" do
      assert function_exported?(PerformanceTracker, :handle_call, 3)
    end

    test "handle_cast/2 callback is defined" do
      assert function_exported?(PerformanceTracker, :handle_cast, 2)
    end
  end

  describe "doctrine compliance" do
    test "module has @moduledoc (DOCS doctrine)" do
      {:docs_v1, _, _, _, module_doc, _, _} = Code.fetch_docs(PerformanceTracker)
      assert module_doc != :hidden, "Module must have @moduledoc (DOCS doctrine)"
      assert module_doc != :none, "Module must have non-empty @moduledoc"
    end

    test "public functions have @doc (DOCS doctrine)" do
      {:docs_v1, _, _, _, _, _, function_docs} = Code.fetch_docs(PerformanceTracker)

      documented =
        for {{:function, name, arity}, _, _, doc, _} <- function_docs,
            doc != :hidden and doc != :none do
          {name, arity}
        end

      assert {:record_request, 4} in documented
      assert {:get_current_metrics, 0} in documented
      assert {:get_endpoint_metrics, 2} in documented
      assert {:list_endpoint_metrics, 0} in documented
      assert {:export_metrics, 1} in documented
      assert {:reset_metrics, 0} in documented
    end
  end
end
