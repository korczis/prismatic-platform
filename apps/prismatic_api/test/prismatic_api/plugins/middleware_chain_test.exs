defmodule PrismaticApi.Plugins.MiddlewareChainTest do
  @moduledoc """
  Comprehensive tests for Middleware Chain.
  NO MERCY, NO DOUBTS - 100% coverage mandate.
  """

  use ExUnit.Case, async: true

  alias PrismaticApi.Plugins.MiddlewareChain

  describe "new/0" do
    test "creates empty middleware chain" do
      chain = MiddlewareChain.new()
      assert %MiddlewareChain{} = chain
      assert chain.middlewares == []
    end
  end

  describe "new/1" do
    test "creates chain with options" do
      chain = MiddlewareChain.new(metrics_enabled: false)
      assert chain.metrics_enabled == false
    end

    test "creates chain with error handler" do
      handler = fn conn, _error -> conn end
      chain = MiddlewareChain.new(error_handler: handler)
      assert chain.error_handler == handler
    end
  end

  describe "add/2" do
    test "adds middleware to chain" do
      chain = MiddlewareChain.new()
      middleware = fn conn, _opts -> {:ok, conn} end
      result = MiddlewareChain.add(chain, middleware)
      assert length(result.middlewares) == 1
    end

    test "adds multiple middlewares" do
      chain = MiddlewareChain.new()
      chain = MiddlewareChain.add(chain, fn conn, _opts -> {:ok, conn} end)
      chain = MiddlewareChain.add(chain, fn conn, _opts -> {:ok, conn} end)
      assert length(chain.middlewares) == 2
    end
  end

  describe "add/3" do
    test "adds middleware with options" do
      chain = MiddlewareChain.new()
      result = MiddlewareChain.add(chain, fn conn, _opts -> {:ok, conn} end, name: "custom")
      assert length(result.middlewares) == 1
      assert hd(result.middlewares).name == "custom"
    end

    test "adds middleware with condition" do
      chain = MiddlewareChain.new()
      condition = fn _conn -> true end
      result = MiddlewareChain.add(chain, fn conn, _opts -> {:ok, conn} end, condition: condition)
      assert hd(result.middlewares).condition == condition
    end
  end

  describe "remove/2" do
    test "removes middleware by name" do
      chain =
        MiddlewareChain.new()
        |> MiddlewareChain.add(fn conn, _opts -> {:ok, conn} end, name: "to_remove")
        |> MiddlewareChain.add(fn conn, _opts -> {:ok, conn} end, name: "to_keep")

      result = MiddlewareChain.remove(chain, "to_remove")
      assert length(result.middlewares) == 1
      assert hd(result.middlewares).name == "to_keep"
    end

    test "returns unchanged chain for non-existent name" do
      chain = MiddlewareChain.new()
      result = MiddlewareChain.remove(chain, "nonexistent")
      assert result.middlewares == []
    end
  end

  describe "execute/2" do
    test "executes middleware chain" do
      chain =
        MiddlewareChain.new(metrics_enabled: false)
        |> MiddlewareChain.add(fn conn, _opts -> {:ok, Map.put(conn, :processed, true)} end)

      conn = %Plug.Conn{private: %{}}
      result = MiddlewareChain.execute(chain, conn)

      assert {:ok, result_conn} = result
      assert result_conn.processed == true
    end

    test "executes empty chain" do
      chain = MiddlewareChain.new(metrics_enabled: false)
      conn = %Plug.Conn{private: %{}}
      result = MiddlewareChain.execute(chain, conn)
      assert {:ok, ^conn} = result
    end

    test "handles middleware error" do
      chain =
        MiddlewareChain.new(metrics_enabled: false)
        |> MiddlewareChain.add(fn _conn, _opts -> {:error, :test_error} end, name: "failing")

      conn = %Plug.Conn{private: %{}}
      result = MiddlewareChain.execute(chain, conn)

      assert {:error, {"failing", :test_error}} = result
    end

    test "handles halt" do
      chain =
        MiddlewareChain.new(metrics_enabled: false)
        |> MiddlewareChain.add(fn conn, _opts -> {:halt, Map.put(conn, :halted, true)} end)
        |> MiddlewareChain.add(fn conn, _opts -> {:ok, Map.put(conn, :should_not_run, true)} end)

      conn = %Plug.Conn{private: %{}}
      result = MiddlewareChain.execute(chain, conn)

      assert {:ok, result_conn} = result
      assert result_conn.halted == true
      refute Map.has_key?(result_conn, :should_not_run)
    end
  end

  describe "middleware_names/1" do
    test "returns list of middleware names" do
      chain =
        MiddlewareChain.new()
        |> MiddlewareChain.add(fn conn, _opts -> {:ok, conn} end, name: "first")
        |> MiddlewareChain.add(fn conn, _opts -> {:ok, conn} end, name: "second")

      names = MiddlewareChain.middleware_names(chain)
      assert names == ["first", "second"]
    end

    test "returns empty list for empty chain" do
      chain = MiddlewareChain.new()
      assert MiddlewareChain.middleware_names(chain) == []
    end
  end

  describe "compose/2" do
    test "composes two chains" do
      chain1 =
        MiddlewareChain.new()
        |> MiddlewareChain.add(fn conn, _opts -> {:ok, conn} end, name: "first")

      chain2 =
        MiddlewareChain.new()
        |> MiddlewareChain.add(fn conn, _opts -> {:ok, conn} end, name: "second")

      composed = MiddlewareChain.compose(chain1, chain2)
      assert length(composed.middlewares) == 2
    end
  end

  describe "set_error_handler/2" do
    test "sets error handler on chain" do
      chain = MiddlewareChain.new()
      handler = fn conn, _error -> conn end
      result = MiddlewareChain.set_error_handler(chain, handler)
      assert result.error_handler == handler
    end
  end
end
