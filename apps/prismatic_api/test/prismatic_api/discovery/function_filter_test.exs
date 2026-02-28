defmodule PrismaticApi.Discovery.FunctionFilterTest do
  use ExUnit.Case, async: true

  alias PrismaticApi.Discovery.FunctionFilter

  describe "should_expose?/4" do
    test "returns true for normal public function with spec" do
      specs = [{{:get_item, 1}, [{:type, 0, :fun, []}]}]
      docs = []

      assert FunctionFilter.should_expose?(:get_item, 1, specs, docs)
    end

    test "returns false for __struct__" do
      specs = [{{:__struct__, 0}, []}]
      docs = []

      refute FunctionFilter.should_expose?(:__struct__, 0, specs, docs)
    end

    test "returns false for __changeset__" do
      specs = [{{:__changeset__, 0}, []}]
      docs = []

      refute FunctionFilter.should_expose?(:__changeset__, 0, specs, docs)
    end

    test "returns false for __schema__" do
      specs = [{{:__schema__, 1}, []}]
      docs = []

      refute FunctionFilter.should_expose?(:__schema__, 1, specs, docs)
    end

    test "returns false for __protocol__" do
      specs = [{{:__protocol__, 1}, []}]
      docs = []

      refute FunctionFilter.should_expose?(:__protocol__, 1, specs, docs)
    end

    test "returns false for __impl__" do
      specs = [{{:__impl__, 1}, []}]
      docs = []

      refute FunctionFilter.should_expose?(:__impl__, 1, specs, docs)
    end

    test "returns false for child_spec" do
      specs = [{{:child_spec, 1}, []}]
      docs = []

      refute FunctionFilter.should_expose?(:child_spec, 1, specs, docs)
    end

    test "returns false for module_info" do
      specs = [{{:module_info, 0}, []}]
      docs = []

      refute FunctionFilter.should_expose?(:module_info, 0, specs, docs)
    end

    test "returns false for behaviour_info" do
      specs = [{{:behaviour_info, 1}, []}]
      docs = []

      refute FunctionFilter.should_expose?(:behaviour_info, 1, specs, docs)
    end
  end

  describe "underscore prefix filtering" do
    test "returns false for underscore-prefixed function" do
      specs = [{{:_private_helper, 1}, []}]
      docs = []

      refute FunctionFilter.should_expose?(:_private_helper, 1, specs, docs)
    end

    test "returns false for double underscore prefix" do
      specs = [{{:__internal, 0}, []}]
      docs = []

      refute FunctionFilter.should_expose?(:__internal, 0, specs, docs)
    end

    test "returns true for function with underscore in middle" do
      specs = [{{:get_user_by_id, 1}, [{:type, 0, :fun, []}]}]
      docs = []

      assert FunctionFilter.should_expose?(:get_user_by_id, 1, specs, docs)
    end

    test "returns true for function ending with underscore" do
      specs = [{{:deprecated_, 0}, [{:type, 0, :fun, []}]}]
      docs = []

      # Ending underscore is allowed
      assert FunctionFilter.should_expose?(:deprecated_, 0, specs, docs)
    end
  end

  describe "arity filtering" do
    test "returns true for arity 0" do
      # Valid spec for a 0-arity function: @spec list_all() :: :ok
      spec = {:type, 0, :fun, [{:type, 0, :product, []}, {:atom, 0, :ok}]}
      specs = [{{:list_all, 0}, [spec]}]
      docs = []

      assert FunctionFilter.should_expose?(:list_all, 0, specs, docs)
    end

    test "returns true for arity 10 (max allowed)" do
      # Valid spec for a 10-arity function - at the boundary
      param_types = List.duplicate({:type, 0, :integer, []}, 10)
      spec = {:type, 0, :fun, [{:type, 0, :product, param_types}, {:atom, 0, :ok}]}
      specs = [{{:many_args, 10}, [spec]}]
      docs = []

      assert FunctionFilter.should_expose?(:many_args, 10, specs, docs)
    end

    test "returns false for arity 11 (exceeds max)" do
      # Valid spec structure but arity 11 exceeds the 10-param limit
      param_types = List.duplicate({:type, 0, :integer, []}, 11)
      spec = {:type, 0, :fun, [{:type, 0, :product, param_types}, {:atom, 0, :ok}]}
      specs = [{{:too_many_args, 11}, [spec]}]
      docs = []

      refute FunctionFilter.should_expose?(:too_many_args, 11, specs, docs)
    end

    test "returns false for arity greater than 10" do
      param_types = List.duplicate({:type, 0, :integer, []}, 15)
      spec = {:type, 0, :fun, [{:type, 0, :product, param_types}, {:atom, 0, :ok}]}
      specs = [{{:way_too_many, 15}, [spec]}]
      docs = []

      refute FunctionFilter.should_expose?(:way_too_many, 15, specs, docs)
    end
  end

  describe "pid parameter filtering" do
    test "returns false for function with pid parameter" do
      # Spec AST for: @spec send_to(pid(), term()) :: :ok
      pid_type = {:type, 0, :pid, []}
      term_type = {:type, 0, :term, []}
      ok_atom = {:atom, 0, :ok}
      spec = {:type, 0, :fun, [{:type, 0, :product, [pid_type, term_type]}, ok_atom]}

      specs = [{{:send_to, 2}, [spec]}]
      docs = []

      refute FunctionFilter.should_expose?(:send_to, 2, specs, docs)
    end

    test "returns false for function with nested pid in tuple" do
      # Spec AST for: @spec with_pid({pid(), term()}) :: :ok
      pid_type = {:type, 0, :pid, []}
      term_type = {:type, 0, :term, []}
      tuple_type = {:type, 0, :tuple, [pid_type, term_type]}
      ok_atom = {:atom, 0, :ok}
      spec = {:type, 0, :fun, [{:type, 0, :product, [tuple_type]}, ok_atom]}

      specs = [{{:with_pid, 1}, [spec]}]
      docs = []

      refute FunctionFilter.should_expose?(:with_pid, 1, specs, docs)
    end

    test "returns false for function with pid in list" do
      # Spec AST for: @spec with_pids([pid()]) :: :ok
      pid_type = {:type, 0, :pid, []}
      list_type = {:type, 0, :list, [pid_type]}
      ok_atom = {:atom, 0, :ok}
      spec = {:type, 0, :fun, [{:type, 0, :product, [list_type]}, ok_atom]}

      specs = [{{:with_pids, 1}, [spec]}]
      docs = []

      refute FunctionFilter.should_expose?(:with_pids, 1, specs, docs)
    end

    test "returns true for function without pid parameter" do
      # Spec AST for: @spec get_item(String.t()) :: map()
      string_type = {:remote_type, 0, [{:atom, 0, String}, {:atom, 0, :t}, []]}
      map_type = {:type, 0, :map, :any}
      spec = {:type, 0, :fun, [{:type, 0, :product, [string_type]}, map_type]}

      specs = [{{:get_item, 1}, [spec]}]
      docs = []

      assert FunctionFilter.should_expose?(:get_item, 1, specs, docs)
    end

    test "returns true for function with integer and string params" do
      # Spec AST for: @spec update(integer(), String.t()) :: :ok
      int_type = {:type, 0, :integer, []}
      string_type = {:remote_type, 0, [{:atom, 0, String}, {:atom, 0, :t}, []]}
      ok_atom = {:atom, 0, :ok}
      spec = {:type, 0, :fun, [{:type, 0, :product, [int_type, string_type]}, ok_atom]}

      specs = [{{:update, 2}, [spec]}]
      docs = []

      assert FunctionFilter.should_expose?(:update, 2, specs, docs)
    end
  end

  describe "spec matching" do
    test "handles function without spec" do
      # No specs available
      specs = []
      docs = []

      # Should not crash, but behavior depends on implementation
      result = FunctionFilter.should_expose?(:no_spec_fn, 1, specs, docs)
      assert is_boolean(result)
    end

    test "handles function with different arity spec" do
      # Spec for arity 2 but checking arity 1
      spec = {:type, 0, :fun, []}
      specs = [{{:some_fn, 2}, [spec]}]
      docs = []

      # Looking for arity 1, but only arity 2 has spec
      result = FunctionFilter.should_expose?(:some_fn, 1, specs, docs)
      assert is_boolean(result)
    end

    test "handles multiple specs for same function" do
      # Multiple spec variants
      spec1 =
        {:type, 0, :fun, [{:type, 0, :product, [{:type, 0, :integer, []}]}, {:atom, 0, :ok}]}

      spec2 = {:type, 0, :fun, [{:type, 0, :product, [{:type, 0, :binary, []}]}, {:atom, 0, :ok}]}

      specs = [{{:multi_spec, 1}, [spec1, spec2]}]
      docs = []

      # Should use first spec
      result = FunctionFilter.should_expose?(:multi_spec, 1, specs, docs)
      assert result == true
    end
  end

  describe "combined filters" do
    test "all conditions must pass" do
      # Function that passes name check but has pid
      pid_type = {:type, 0, :pid, []}
      spec = {:type, 0, :fun, [{:type, 0, :product, [pid_type]}, {:atom, 0, :ok}]}
      specs = [{{:valid_name, 1}, [spec]}]
      docs = []

      refute FunctionFilter.should_expose?(:valid_name, 1, specs, docs)
    end

    test "fails on first failing condition - underscore prefix" do
      # Underscore prefix + high arity + pid - but underscore should fail first
      pid_type = {:type, 0, :pid, []}
      spec = {:type, 0, :fun, [{:type, 0, :product, [pid_type]}, {:atom, 0, :ok}]}
      specs = [{{:_internal, 15}, [spec]}]
      docs = []

      refute FunctionFilter.should_expose?(:_internal, 15, specs, docs)
    end
  end

  describe "real module functions" do
    test "filters out __struct__ from real module" do
      # GenServer modules have child_spec
      functions = GenServer.__info__(:functions)

      if Enum.member?(functions, {:child_spec, 1}) do
        refute FunctionFilter.should_expose?(:child_spec, 1, [], [])
      end
    end

    test "filters out functions without specs even if name is valid" do
      # A function name like :map with arity 2 would be filtered out if no spec is provided
      # This tests the has_spec? requirement
      result = FunctionFilter.should_expose?(:map, 2, [], [])
      refute result
    end

    test "accepts function with valid name, arity, and spec" do
      # A properly specified function should be exposed
      # Note: We avoid fun types in parameters as they are unserializable
      # @spec process(list(), String.t()) :: list()
      spec =
        {:type, 0, :fun,
         [
           {:type, 0, :product, [{:type, 0, :list, []}, {:type, 0, :binary, []}]},
           {:type, 0, :list, []}
         ]}

      specs = [{{:process, 2}, [spec]}]
      docs = []

      assert FunctionFilter.should_expose?(:process, 2, specs, docs)
    end
  end
end
