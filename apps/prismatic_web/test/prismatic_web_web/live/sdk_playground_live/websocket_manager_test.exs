defmodule PrismaticWeb.SdkPlaygroundLive.WebSocketManagerTest do
  @moduledoc false
  use ExUnit.Case, async: true

  alias PrismaticWeb.SdkPlaygroundLive.WebSocketManager

  describe "module" do
    test "module exists and is loaded" do
      assert Code.ensure_loaded?(WebSocketManager)
    end
  end

  describe "public API" do
    test "exports expected functions" do
      exports = WebSocketManager.__info__(:functions)
      assert {:start_link, 0} in exports or {:start_link, 1} in exports
      assert {:connect, 1} in exports
      assert {:disconnect, 1} in exports
      assert {:send_message, 2} in exports
      assert {:get_connection_status, 1} in exports
      assert {:list_connections, 0} in exports
    end

    test "is a GenServer" do
      behaviours =
        :attributes
        |> WebSocketManager.__info__()
        |> Keyword.get_values(:behaviour)
        |> List.flatten()

      assert GenServer in behaviours
    end
  end

  describe "GenServer callbacks" do
    test "init/1 callback is defined" do
      assert function_exported?(WebSocketManager, :init, 1)
    end

    test "handle_call/3 callback is defined" do
      assert function_exported?(WebSocketManager, :handle_call, 3)
    end

    test "handle_cast/2 callback is defined" do
      assert function_exported?(WebSocketManager, :handle_cast, 2)
    end
  end

  describe "doctrine compliance" do
    test "module has @moduledoc (DOCS doctrine)" do
      {:docs_v1, _, _, _, module_doc, _, _} = Code.fetch_docs(WebSocketManager)
      assert module_doc != :hidden, "Module must have @moduledoc (DOCS doctrine)"
      assert module_doc != :none, "Module must have non-empty @moduledoc"
    end

    test "public functions have @doc (DOCS doctrine)" do
      {:docs_v1, _, _, _, _, _, function_docs} = Code.fetch_docs(WebSocketManager)

      documented =
        for {{:function, name, arity}, _, _, doc, _} <- function_docs,
            doc != :hidden and doc != :none do
          {name, arity}
        end

      assert {:connect, 1} in documented
      assert {:disconnect, 1} in documented
      assert {:send_message, 2} in documented
      assert {:get_connection_status, 1} in documented
      assert {:list_connections, 0} in documented
    end
  end
end
