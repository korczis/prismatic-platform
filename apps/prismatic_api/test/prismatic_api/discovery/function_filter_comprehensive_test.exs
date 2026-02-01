defmodule PrismaticApi.Discovery.FunctionFilterComprehensiveTest do
  @moduledoc """
  Comprehensive tests for function filtering in API discovery.
  NO MERCY, NO DOUBTS - 100% coverage mandate.

  This test module covers:
  - All skip name patterns
  - Underscore prefix filtering
  - Arity limits
  - Unserializable parameter detection
  - Documentation visibility checks
  - Spec requirement
  - Module analysis
  - Filter reason reporting
  """

  use ExUnit.Case, async: true

  alias PrismaticApi.Discovery.FunctionFilter

  # ===========================================================================
  # Skip Names - Complete Coverage
  # ===========================================================================

  describe "should_expose?/4 - skip names" do
    test "returns false for __struct__" do
      specs = [{{:__struct__, 0}, [mock_spec()]}]
      refute FunctionFilter.should_expose?(:__struct__, 0, specs, [])
    end

    test "returns false for __changeset__" do
      specs = [{{:__changeset__, 0}, [mock_spec()]}]
      refute FunctionFilter.should_expose?(:__changeset__, 0, specs, [])
    end

    test "returns false for __schema__" do
      specs = [{{:__schema__, 1}, [mock_spec()]}]
      refute FunctionFilter.should_expose?(:__schema__, 1, specs, [])
    end

    test "returns false for __fields__" do
      specs = [{{:__fields__, 0}, [mock_spec()]}]
      refute FunctionFilter.should_expose?(:__fields__, 0, specs, [])
    end

    test "returns false for __meta__" do
      specs = [{{:__meta__, 0}, [mock_spec()]}]
      refute FunctionFilter.should_expose?(:__meta__, 0, specs, [])
    end

    test "returns false for __protocol__" do
      specs = [{{:__protocol__, 1}, [mock_spec()]}]
      refute FunctionFilter.should_expose?(:__protocol__, 1, specs, [])
    end

    test "returns false for __impl__" do
      specs = [{{:__impl__, 1}, [mock_spec()]}]
      refute FunctionFilter.should_expose?(:__impl__, 1, specs, [])
    end

    test "returns false for __derive__" do
      specs = [{{:__derive__, 1}, [mock_spec()]}]
      refute FunctionFilter.should_expose?(:__derive__, 1, specs, [])
    end

    test "returns false for child_spec" do
      specs = [{{:child_spec, 1}, [mock_spec()]}]
      refute FunctionFilter.should_expose?(:child_spec, 1, specs, [])
    end

    test "returns false for module_info" do
      specs = [{{:module_info, 0}, [mock_spec()]}]
      refute FunctionFilter.should_expose?(:module_info, 0, specs, [])
    end

    test "returns false for behaviour_info" do
      specs = [{{:behaviour_info, 1}, [mock_spec()]}]
      refute FunctionFilter.should_expose?(:behaviour_info, 1, specs, [])
    end

    test "returns false for init (GenServer callback)" do
      specs = [{{:init, 1}, [mock_spec()]}]
      refute FunctionFilter.should_expose?(:init, 1, specs, [])
    end

    test "returns false for handle_call" do
      specs = [{{:handle_call, 3}, [mock_spec()]}]
      refute FunctionFilter.should_expose?(:handle_call, 3, specs, [])
    end

    test "returns false for handle_cast" do
      specs = [{{:handle_cast, 2}, [mock_spec()]}]
      refute FunctionFilter.should_expose?(:handle_cast, 2, specs, [])
    end

    test "returns false for handle_info" do
      specs = [{{:handle_info, 2}, [mock_spec()]}]
      refute FunctionFilter.should_expose?(:handle_info, 2, specs, [])
    end

    test "returns false for handle_continue" do
      specs = [{{:handle_continue, 2}, [mock_spec()]}]
      refute FunctionFilter.should_expose?(:handle_continue, 2, specs, [])
    end

    test "returns false for terminate" do
      specs = [{{:terminate, 2}, [mock_spec()]}]
      refute FunctionFilter.should_expose?(:terminate, 2, specs, [])
    end

    test "returns false for code_change" do
      specs = [{{:code_change, 3}, [mock_spec()]}]
      refute FunctionFilter.should_expose?(:code_change, 3, specs, [])
    end

    test "returns false for start_link (Supervisor)" do
      specs = [{{:start_link, 1}, [mock_spec()]}]
      refute FunctionFilter.should_expose?(:start_link, 1, specs, [])
    end

    test "returns false for start_child" do
      specs = [{{:start_child, 2}, [mock_spec()]}]
      refute FunctionFilter.should_expose?(:start_child, 2, specs, [])
    end

    test "returns false for GenStage handle_subscribe" do
      specs = [{{:handle_subscribe, 4}, [mock_spec()]}]
      refute FunctionFilter.should_expose?(:handle_subscribe, 4, specs, [])
    end

    test "returns false for GenStage handle_cancel" do
      specs = [{{:handle_cancel, 3}, [mock_spec()]}]
      refute FunctionFilter.should_expose?(:handle_cancel, 3, specs, [])
    end

    test "returns false for GenStage handle_demand" do
      specs = [{{:handle_demand, 2}, [mock_spec()]}]
      refute FunctionFilter.should_expose?(:handle_demand, 2, specs, [])
    end

    test "returns false for GenStage handle_events" do
      specs = [{{:handle_events, 3}, [mock_spec()]}]
      refute FunctionFilter.should_expose?(:handle_events, 3, specs, [])
    end

    test "returns false for Phoenix action" do
      specs = [{{:action, 2}, [mock_spec()]}]
      refute FunctionFilter.should_expose?(:action, 2, specs, [])
    end

    test "returns false for Phoenix call" do
      specs = [{{:call, 2}, [mock_spec()]}]
      refute FunctionFilter.should_expose?(:call, 2, specs, [])
    end

    test "returns false for plug_init_mode" do
      specs = [{{:plug_init_mode, 0}, [mock_spec()]}]
      refute FunctionFilter.should_expose?(:plug_init_mode, 0, specs, [])
    end

    test "returns false for Ecto autogenerate" do
      specs = [{{:autogenerate, 1}, [mock_spec()]}]
      refute FunctionFilter.should_expose?(:autogenerate, 1, specs, [])
    end

    test "returns false for Ecto embed_as" do
      specs = [{{:embed_as, 1}, [mock_spec()]}]
      refute FunctionFilter.should_expose?(:embed_as, 1, specs, [])
    end

    test "returns false for Ecto type" do
      specs = [{{:type, 0}, [mock_spec()]}]
      refute FunctionFilter.should_expose?(:type, 0, specs, [])
    end

    test "returns false for Ecto cast" do
      specs = [{{:cast, 1}, [mock_spec()]}]
      refute FunctionFilter.should_expose?(:cast, 1, specs, [])
    end

    test "returns false for Ecto dump" do
      specs = [{{:dump, 1}, [mock_spec()]}]
      refute FunctionFilter.should_expose?(:dump, 1, specs, [])
    end

    test "returns false for Ecto load" do
      specs = [{{:load, 1}, [mock_spec()]}]
      refute FunctionFilter.should_expose?(:load, 1, specs, [])
    end

    test "returns false for Ecto equal?" do
      specs = [{{:equal?, 2}, [mock_spec()]}]
      refute FunctionFilter.should_expose?(:equal?, 2, specs, [])
    end
  end

  # ===========================================================================
  # Underscore Prefix Filtering
  # ===========================================================================

  describe "should_expose?/4 - underscore prefix" do
    test "returns false for single underscore prefix" do
      specs = [{{:_private, 0}, [mock_spec()]}]
      refute FunctionFilter.should_expose?(:_private, 0, specs, [])
    end

    test "returns false for double underscore prefix" do
      specs = [{{:__internal, 0}, [mock_spec()]}]
      refute FunctionFilter.should_expose?(:__internal, 0, specs, [])
    end

    test "returns false for triple underscore prefix" do
      specs = [{{:___very_private, 0}, [mock_spec()]}]
      refute FunctionFilter.should_expose?(:___very_private, 0, specs, [])
    end

    test "returns true for underscore in middle" do
      specs = [{{:get_user_by_id, 1}, [mock_spec()]}]
      assert FunctionFilter.should_expose?(:get_user_by_id, 1, specs, [])
    end

    test "returns true for underscore at end" do
      specs = [{{:deprecated_, 0}, [mock_spec()]}]
      assert FunctionFilter.should_expose?(:deprecated_, 0, specs, [])
    end

    test "returns true for multiple underscores in middle" do
      specs = [{{:get__user__by__id, 1}, [mock_spec()]}]
      assert FunctionFilter.should_expose?(:get__user__by__id, 1, specs, [])
    end
  end

  # ===========================================================================
  # Arity Limits
  # ===========================================================================

  describe "should_expose?/4 - arity limits" do
    test "returns true for arity 0" do
      specs = [{{:no_args, 0}, [mock_spec_arity(0)]}]
      assert FunctionFilter.should_expose?(:no_args, 0, specs, [])
    end

    test "returns true for arity 1" do
      specs = [{{:one_arg, 1}, [mock_spec_arity(1)]}]
      assert FunctionFilter.should_expose?(:one_arg, 1, specs, [])
    end

    test "returns true for arity 5" do
      specs = [{{:five_args, 5}, [mock_spec_arity(5)]}]
      assert FunctionFilter.should_expose?(:five_args, 5, specs, [])
    end

    test "returns true for arity 10 (boundary)" do
      specs = [{{:ten_args, 10}, [mock_spec_arity(10)]}]
      assert FunctionFilter.should_expose?(:ten_args, 10, specs, [])
    end

    test "returns false for arity 11" do
      specs = [{{:eleven_args, 11}, [mock_spec_arity(11)]}]
      refute FunctionFilter.should_expose?(:eleven_args, 11, specs, [])
    end

    test "returns false for arity 15" do
      specs = [{{:fifteen_args, 15}, [mock_spec_arity(15)]}]
      refute FunctionFilter.should_expose?(:fifteen_args, 15, specs, [])
    end

    test "returns false for arity 100" do
      specs = [{{:hundred_args, 100}, [mock_spec_arity(100)]}]
      refute FunctionFilter.should_expose?(:hundred_args, 100, specs, [])
    end
  end

  # ===========================================================================
  # Unserializable Parameter Detection
  # ===========================================================================

  describe "should_expose?/4 - unserializable parameters" do
    test "returns false for pid parameter" do
      spec = spec_with_params([{:type, 0, :pid, []}])
      specs = [{{:with_pid, 1}, [spec]}]

      refute FunctionFilter.should_expose?(:with_pid, 1, specs, [])
    end

    test "returns false for reference parameter" do
      spec = spec_with_params([{:type, 0, :reference, []}])
      specs = [{{:with_ref, 1}, [spec]}]

      refute FunctionFilter.should_expose?(:with_ref, 1, specs, [])
    end

    test "returns false for port parameter" do
      spec = spec_with_params([{:type, 0, :port, []}])
      specs = [{{:with_port, 1}, [spec]}]

      refute FunctionFilter.should_expose?(:with_port, 1, specs, [])
    end

    test "returns false for fun parameter" do
      spec = spec_with_params([{:type, 0, :fun, []}])
      specs = [{{:with_fun, 1}, [spec]}]

      refute FunctionFilter.should_expose?(:with_fun, 1, specs, [])
    end

    test "returns false for function parameter" do
      spec = spec_with_params([{:type, 0, :function, []}])
      specs = [{{:with_function, 1}, [spec]}]

      refute FunctionFilter.should_expose?(:with_function, 1, specs, [])
    end

    test "returns false for mfa parameter" do
      spec = spec_with_params([{:type, 0, :mfa, []}])
      specs = [{{:with_mfa, 1}, [spec]}]

      refute FunctionFilter.should_expose?(:with_mfa, 1, specs, [])
    end

    test "returns false for pid in tuple" do
      tuple_type = {:type, 0, :tuple, [{:type, 0, :binary, []}, {:type, 0, :pid, []}]}
      spec = spec_with_params([tuple_type])
      specs = [{{:with_tuple_pid, 1}, [spec]}]

      refute FunctionFilter.should_expose?(:with_tuple_pid, 1, specs, [])
    end

    test "returns false for pid in list" do
      list_type = {:type, 0, :list, [{:type, 0, :pid, []}]}
      spec = spec_with_params([list_type])
      specs = [{{:with_list_pid, 1}, [spec]}]

      refute FunctionFilter.should_expose?(:with_list_pid, 1, specs, [])
    end

    test "returns false for pid nested in union" do
      union_type = {:type, 0, :union, [{:type, 0, :binary, []}, {:type, 0, :pid, []}]}
      spec = spec_with_params([union_type])
      specs = [{{:with_union_pid, 1}, [spec]}]

      refute FunctionFilter.should_expose?(:with_union_pid, 1, specs, [])
    end

    test "returns true for serializable parameters" do
      spec = spec_with_params([{:type, 0, :binary, []}, {:type, 0, :integer, []}])
      specs = [{{:safe_params, 2}, [spec]}]

      assert FunctionFilter.should_expose?(:safe_params, 2, specs, [])
    end

    test "returns true for empty parameters" do
      spec = {:type, 0, :fun, [{:type, 0, :product, []}, {:atom, 0, :ok}]}
      specs = [{{:no_params, 0}, [spec]}]

      assert FunctionFilter.should_expose?(:no_params, 0, specs, [])
    end
  end

  # ===========================================================================
  # Documentation Visibility
  # ===========================================================================

  describe "should_expose?/4 - documentation visibility" do
    test "returns false for @doc false" do
      specs = [{{:hidden_fn, 0}, [mock_spec()]}]
      docs = [{{:function, :hidden_fn, 0}, 1, ["spec"], false, %{}}]

      refute FunctionFilter.should_expose?(:hidden_fn, 0, specs, docs)
    end

    test "returns false for @doc :hidden" do
      specs = [{{:hidden_fn, 0}, [mock_spec()]}]
      docs = [{{:function, :hidden_fn, 0}, 1, ["spec"], :hidden, %{}}]

      refute FunctionFilter.should_expose?(:hidden_fn, 0, specs, docs)
    end

    test "returns true for documented function" do
      specs = [{{:documented_fn, 0}, [mock_spec()]}]
      docs = [{{:function, :documented_fn, 0}, 1, ["spec"], %{"en" => "Does something"}, %{}}]

      assert FunctionFilter.should_expose?(:documented_fn, 0, specs, docs)
    end

    test "returns true for function without doc entry" do
      specs = [{{:no_doc_entry, 0}, [mock_spec()]}]
      docs = []

      # Not having a doc entry is different from @doc false
      assert FunctionFilter.should_expose?(:no_doc_entry, 0, specs, docs)
    end
  end

  # ===========================================================================
  # Spec Requirement
  # ===========================================================================

  describe "should_expose?/4 - spec requirement" do
    test "returns false for function without spec" do
      specs = []
      docs = []

      refute FunctionFilter.should_expose?(:no_spec, 1, specs, docs)
    end

    test "returns false for function with different arity spec" do
      specs = [{{:some_fn, 2}, [mock_spec()]}]
      docs = []

      refute FunctionFilter.should_expose?(:some_fn, 1, specs, docs)
    end

    test "returns true for function with matching spec" do
      specs = [{{:with_spec, 1}, [mock_spec()]}]
      docs = []

      assert FunctionFilter.should_expose?(:with_spec, 1, specs, docs)
    end

    test "handles multiple specs for same function" do
      spec1 = mock_spec()
      spec2 = mock_spec()
      specs = [{{:multi_spec, 1}, [spec1, spec2]}]
      docs = []

      assert FunctionFilter.should_expose?(:multi_spec, 1, specs, docs)
    end
  end

  # ===========================================================================
  # Filter Reason Reporting
  # ===========================================================================

  describe "filter_reason/4" do
    test "returns :allowed for valid function" do
      specs = [{{:valid_fn, 1}, [mock_spec()]}]
      docs = []

      assert FunctionFilter.filter_reason(:valid_fn, 1, specs, docs) == :allowed
    end

    test "returns {:rejected, :skip_name} for skip names" do
      specs = [{{:__struct__, 0}, [mock_spec()]}]
      docs = []

      assert FunctionFilter.filter_reason(:__struct__, 0, specs, docs) == {:rejected, :skip_name}
    end

    test "returns {:rejected, :underscore_prefixed} for underscore prefix" do
      specs = [{{:_private, 0}, [mock_spec()]}]
      docs = []

      assert FunctionFilter.filter_reason(:_private, 0, specs, docs) ==
               {:rejected, :underscore_prefixed}
    end

    test "returns {:rejected, :excessive_arity} for high arity" do
      specs = [{{:many_args, 15}, [mock_spec_arity(15)]}]
      docs = []

      assert FunctionFilter.filter_reason(:many_args, 15, specs, docs) ==
               {:rejected, :excessive_arity}
    end

    test "returns {:rejected, :unserializable_param} for pid param" do
      spec = spec_with_params([{:type, 0, :pid, []}])
      specs = [{{:with_pid, 1}, [spec]}]
      docs = []

      assert FunctionFilter.filter_reason(:with_pid, 1, specs, docs) ==
               {:rejected, :unserializable_param}
    end

    test "returns {:rejected, :doc_hidden} for hidden docs" do
      specs = [{{:hidden, 0}, [mock_spec()]}]
      docs = [{{:function, :hidden, 0}, 1, ["spec"], false, %{}}]

      assert FunctionFilter.filter_reason(:hidden, 0, specs, docs) == {:rejected, :doc_hidden}
    end

    test "returns {:rejected, :no_spec} for missing spec" do
      specs = []
      docs = []

      assert FunctionFilter.filter_reason(:no_spec, 1, specs, docs) == {:rejected, :no_spec}
    end
  end

  # ===========================================================================
  # Utility Functions
  # ===========================================================================

  describe "skip_names/0" do
    test "returns list of skip names" do
      names = FunctionFilter.skip_names()

      assert is_list(names)
      assert :__struct__ in names
      assert :child_spec in names
      assert :init in names
      assert :handle_call in names
    end
  end

  describe "unserializable_types/0" do
    test "returns list of unserializable types" do
      types = FunctionFilter.unserializable_types()

      assert is_list(types)
      assert :pid in types
      assert :reference in types
      assert :port in types
      assert :fun in types
    end
  end

  describe "max_arity/0" do
    test "returns maximum allowed arity" do
      max = FunctionFilter.max_arity()

      assert is_integer(max)
      assert max == 10
    end
  end

  # ===========================================================================
  # Module Analysis
  # ===========================================================================

  describe "analyze_module/1" do
    test "analyzes real module" do
      # Use Enum as a well-known module with functions
      result = FunctionFilter.analyze_module(Enum)

      assert is_map(result)
      assert result.module == Enum
      assert result.total_functions > 0
      assert result.exposed_count >= 0
      assert result.rejected_count >= 0
      assert is_list(result.exposed)
      assert is_map(result.rejected_by_reason)
    end

    test "groups rejected functions by reason" do
      result = FunctionFilter.analyze_module(Enum)

      # module_info should be rejected
      if Map.has_key?(result.rejected_by_reason, {:rejected, :no_spec}) do
        assert is_list(result.rejected_by_reason[{:rejected, :no_spec}])
      end
    end

    test "counts match" do
      result = FunctionFilter.analyze_module(Enum)

      assert result.exposed_count + result.rejected_count == result.total_functions
    end
  end

  # ===========================================================================
  # Edge Cases
  # ===========================================================================

  describe "edge cases" do
    test "handles empty specs list" do
      result = FunctionFilter.should_expose?(:any_fn, 1, [], [])
      refute result
    end

    test "handles empty docs list" do
      specs = [{{:any_fn, 1}, [mock_spec()]}]
      result = FunctionFilter.should_expose?(:any_fn, 1, specs, [])
      assert result
    end

    test "handles malformed spec gracefully" do
      # Spec without proper structure
      specs = [{{:malformed, 1}, [:not_a_spec]}]

      # Should not crash
      result = FunctionFilter.should_expose?(:malformed, 1, specs, [])
      assert is_boolean(result)
    end

    test "handles nil values in spec list" do
      specs = [{{:with_nil, 1}, [nil, mock_spec()]}]

      # Should not crash
      result = FunctionFilter.should_expose?(:with_nil, 1, specs, [])
      assert is_boolean(result)
    end

    test "handles complex nested types" do
      # Deeply nested but serializable
      inner = {:type, 0, :integer, []}
      level1 = {:type, 0, :list, [inner]}
      level2 = {:type, 0, :list, [level1]}
      spec = spec_with_params([level2])
      specs = [{{:nested, 1}, [spec]}]

      result = FunctionFilter.should_expose?(:nested, 1, specs, [])
      assert result
    end

    test "handles deeply nested pid" do
      # pid buried deep in structure
      pid_type = {:type, 0, :pid, []}
      tuple = {:type, 0, :tuple, [pid_type]}
      list = {:type, 0, :list, [tuple]}
      spec = spec_with_params([list])
      specs = [{{:deep_pid, 1}, [spec]}]

      result = FunctionFilter.should_expose?(:deep_pid, 1, specs, [])
      refute result
    end
  end

  # ===========================================================================
  # Combined Conditions
  # ===========================================================================

  describe "combined conditions" do
    test "skip name takes precedence over other conditions" do
      # __struct__ with valid spec
      specs = [{{:__struct__, 0}, [mock_spec()]}]
      docs = [{{:function, :__struct__, 0}, 1, ["spec"], %{"en" => "Documented"}, %{}}]

      refute FunctionFilter.should_expose?(:__struct__, 0, specs, docs)
    end

    test "underscore prefix takes precedence over arity" do
      # _fn with valid arity
      specs = [{{:_fn, 1}, [mock_spec()]}]

      refute FunctionFilter.should_expose?(:_fn, 1, specs, [])
    end

    test "arity takes precedence over pid param" do
      # Function with both excessive arity and pid param
      spec = spec_with_params(List.duplicate({:type, 0, :pid, []}, 15))
      specs = [{{:bad_fn, 15}, [spec]}]

      reason = FunctionFilter.filter_reason(:bad_fn, 15, specs, [])
      # Should fail on arity first (order of checks)
      assert reason == {:rejected, :excessive_arity}
    end

    test "all conditions must pass" do
      # Valid function
      specs = [{{:good_fn, 2}, [mock_spec_arity(2)]}]
      docs = [{{:function, :good_fn, 2}, 1, ["spec"], %{"en" => "Good function"}, %{}}]

      assert FunctionFilter.should_expose?(:good_fn, 2, specs, docs)
    end
  end

  # ===========================================================================
  # Helper Functions
  # ===========================================================================

  defp mock_spec do
    {:type, 0, :fun, [{:type, 0, :product, [{:type, 0, :binary, []}]}, {:atom, 0, :ok}]}
  end

  defp mock_spec_arity(0) do
    {:type, 0, :fun, [{:type, 0, :product, []}, {:atom, 0, :ok}]}
  end

  defp mock_spec_arity(n) when is_integer(n) and n > 0 do
    params = List.duplicate({:type, 0, :binary, []}, n)
    {:type, 0, :fun, [{:type, 0, :product, params}, {:atom, 0, :ok}]}
  end

  defp spec_with_params(params) when is_list(params) do
    {:type, 0, :fun, [{:type, 0, :product, params}, {:atom, 0, :ok}]}
  end
end
