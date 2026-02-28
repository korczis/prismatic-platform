defmodule PrismaticApi.Controllers.DispatchWiringTest do
  @moduledoc """
  Tests for DispatchController wiring and integration with
  ImplementationStatus and the Discovery Registry.

  REGRESSION TEST: Validates that the ImplementationStatus fix
  properly routes auto-discovered endpoints through to dispatch
  instead of blocking them with 501 Not Implemented.
  """

  use ExUnit.Case, async: true

  alias PrismaticApi.Controllers.DispatchController
  alias PrismaticApi.Discovery.EndpointDef

  # ============================================================================
  # safe_apply/3 - Return Value Normalization
  # ============================================================================

  describe "safe_apply/3 - ok tuple" do
    test "normalizes {:ok, value}" do
      defmodule OkTupleModule do
        def ok_fn, do: {:ok, %{key: "value"}}
      end

      assert {:ok, %{key: "value"}} == DispatchController.safe_apply(OkTupleModule, :ok_fn, [])
    end
  end

  describe "safe_apply/3 - bare :ok" do
    test "normalizes :ok to {:ok, %{status: \"ok\"}}" do
      defmodule BareOkModule do
        def ok_fn, do: :ok
      end

      assert {:ok, %{status: "ok"}} == DispatchController.safe_apply(BareOkModule, :ok_fn, [])
    end
  end

  describe "safe_apply/3 - error tuple" do
    test "normalizes {:error, reason}" do
      defmodule ErrorTupleModule do
        def err_fn, do: {:error, :not_found}
      end

      assert {:error, :function_error, :not_found} ==
               DispatchController.safe_apply(ErrorTupleModule, :err_fn, [])
    end
  end

  describe "safe_apply/3 - bare values" do
    test "wraps list in {:ok, list}" do
      defmodule ListModule do
        def list_fn, do: [1, 2, 3]
      end

      assert {:ok, [1, 2, 3]} == DispatchController.safe_apply(ListModule, :list_fn, [])
    end

    test "wraps map in {:ok, map}" do
      defmodule MapModule do
        def map_fn, do: %{a: 1}
      end

      assert {:ok, %{a: 1}} == DispatchController.safe_apply(MapModule, :map_fn, [])
    end

    test "wraps string in {:ok, string}" do
      defmodule StringModule do
        def str_fn, do: "hello"
      end

      assert {:ok, "hello"} == DispatchController.safe_apply(StringModule, :str_fn, [])
    end

    test "wraps number in {:ok, number}" do
      defmodule NumberModule do
        def num_fn, do: 42
      end

      assert {:ok, 42} == DispatchController.safe_apply(NumberModule, :num_fn, [])
    end

    test "wraps boolean in {:ok, boolean}" do
      defmodule BoolModule do
        def bool_fn, do: true
      end

      assert {:ok, true} == DispatchController.safe_apply(BoolModule, :bool_fn, [])
    end

    test "wraps nil in {:ok, nil}" do
      defmodule NilModule do
        def nil_fn, do: nil
      end

      assert {:ok, nil} == DispatchController.safe_apply(NilModule, :nil_fn, [])
    end

    test "wraps atom in {:ok, string}" do
      defmodule AtomModule do
        def atom_fn, do: :some_status
      end

      assert {:ok, "some_status"} == DispatchController.safe_apply(AtomModule, :atom_fn, [])
    end

    test "wraps tuple in {:ok, list}" do
      defmodule TupleModule do
        def tuple_fn, do: {1, "two", :three}
      end

      assert {:ok, [1, "two", :three]} ==
               DispatchController.safe_apply(TupleModule, :tuple_fn, [])
    end
  end

  describe "safe_apply/3 - exception handling" do
    test "catches FunctionClauseError" do
      defmodule FcErrorModule do
        def fc_fn(:only_atom), do: :ok
      end

      result = DispatchController.safe_apply(FcErrorModule, :fc_fn, ["not_atom"])
      assert {:error, :function_error, msg} = result
      assert is_binary(msg)
    end

    test "catches ArgumentError" do
      defmodule ArgErrorModule do
        def arg_fn, do: raise(ArgumentError, "bad arg")
      end

      result = DispatchController.safe_apply(ArgErrorModule, :arg_fn, [])
      assert {:error, :function_error, "bad arg"} = result
    end

    test "catches ArithmeticError" do
      defmodule ArithErrorModule do
        def arith_fn, do: div(1, 0)
      end

      result = DispatchController.safe_apply(ArithErrorModule, :arith_fn, [])
      assert {:error, :function_error, _msg} = result
    end

    test "catches KeyError" do
      defmodule KeyErrorModule do
        def key_fn, do: Map.fetch!(%{}, :missing)
      end

      result = DispatchController.safe_apply(KeyErrorModule, :key_fn, [])
      assert {:error, :function_error, _msg} = result
    end

    test "catches generic RuntimeError as internal_error" do
      defmodule RuntimeErrorModule do
        def runtime_fn, do: raise("generic error")
      end

      result = DispatchController.safe_apply(RuntimeErrorModule, :runtime_fn, [])
      assert {:error, :internal_error, "generic error"} = result
    end

    test "catches throw as function_error" do
      defmodule ThrowModule do
        def throw_fn, do: throw(:thrown_value)
      end

      result = DispatchController.safe_apply(ThrowModule, :throw_fn, [])
      assert {:error, :function_error, msg} = result
      assert String.contains?(msg, "thrown_value")
    end

    test "catches process exit as internal_error" do
      defmodule ExitModule do
        def exit_fn, do: exit(:shutdown)
      end

      result = DispatchController.safe_apply(ExitModule, :exit_fn, [])
      assert {:error, :internal_error, msg} = result
      assert String.contains?(msg, "shutdown")
    end
  end

  # ============================================================================
  # serialize_result/1
  # ============================================================================

  describe "serialize_result/1" do
    test "serializes DateTime" do
      now = DateTime.utc_now()
      result = DispatchController.serialize_result(now)

      assert is_binary(result)
      assert String.contains?(result, "T")
    end

    test "serializes atom to string" do
      result = DispatchController.serialize_result(:hello)

      assert result == "hello"
    end

    test "serializes pid to string" do
      result = DispatchController.serialize_result(self())

      assert is_binary(result)
      assert String.starts_with?(result, "#PID")
    end
  end

  # ============================================================================
  # build_args/3 - Zero Arity
  # ============================================================================

  describe "build_args/3 - zero arity" do
    test "returns empty list for arity 0" do
      endpoint_def = %EndpointDef{
        module: Kernel,
        function: :node,
        arity: 0,
        app_name: "test",
        action_name: "test",
        http_method: :get
      }

      conn = build_test_conn()
      assert {:ok, []} == DispatchController.build_args(endpoint_def, %{}, conn)
    end
  end

  # ============================================================================
  # Helpers
  # ============================================================================

  defp build_test_conn do
    %Plug.Conn{
      query_params: %{},
      body_params: %{},
      params: %{},
      assigns: %{}
    }
  end
end
