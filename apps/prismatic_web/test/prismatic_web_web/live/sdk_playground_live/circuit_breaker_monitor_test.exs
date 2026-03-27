defmodule PrismaticWeb.SdkPlaygroundLive.CircuitBreakerMonitorTest do
  @moduledoc false
  use ExUnit.Case, async: true

  alias PrismaticWeb.SdkPlaygroundLive.CircuitBreakerMonitor

  describe "module" do
    test "module exists and is loaded" do
      assert Code.ensure_loaded?(CircuitBreakerMonitor)
    end
  end

  describe "public API" do
    test "exports expected functions" do
      exports = CircuitBreakerMonitor.__info__(:functions)
      assert {:start_link, 0} in exports or {:start_link, 1} in exports
      assert {:get_status_all, 0} in exports
      assert {:get_status, 1} in exports
      assert {:record_success, 1} in exports
      assert {:record_failure, 2} in exports
      assert {:reset_circuit, 1} in exports
      assert {:update_config, 2} in exports
    end

    test "is a GenServer" do
      behaviours =
        :attributes
        |> CircuitBreakerMonitor.__info__()
        |> Keyword.get_values(:behaviour)
        |> List.flatten()

      assert GenServer in behaviours
    end
  end

  describe "GenServer callbacks" do
    test "init/1 callback is defined" do
      assert function_exported?(CircuitBreakerMonitor, :init, 1)
    end

    test "handle_call/3 callback is defined" do
      assert function_exported?(CircuitBreakerMonitor, :handle_call, 3)
    end

    test "handle_cast/2 callback is defined" do
      assert function_exported?(CircuitBreakerMonitor, :handle_cast, 2)
    end
  end

  describe "doctrine compliance" do
    test "module has @moduledoc (DOCS doctrine)" do
      {:docs_v1, _, _, _, module_doc, _, _} = Code.fetch_docs(CircuitBreakerMonitor)
      assert module_doc != :hidden, "Module must have @moduledoc (DOCS doctrine)"
      assert module_doc != :none, "Module must have non-empty @moduledoc"
    end

    test "public functions have @doc (DOCS doctrine)" do
      {:docs_v1, _, _, _, _, _, function_docs} = Code.fetch_docs(CircuitBreakerMonitor)

      documented =
        for {{:function, name, arity}, _, _, doc, _} <- function_docs,
            doc != :hidden and doc != :none do
          {name, arity}
        end

      assert {:get_status_all, 0} in documented
      assert {:get_status, 1} in documented
      assert {:record_success, 1} in documented
      assert {:record_failure, 2} in documented
      assert {:reset_circuit, 1} in documented
      assert {:update_config, 2} in documented
    end
  end
end
