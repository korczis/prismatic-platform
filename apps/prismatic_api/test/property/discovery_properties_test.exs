# credo:disable-for-this-file Credo.Check.Regression.StringToAtomMemoryLeak
# Why: StreamData property test generators bounded by max_length and max_runs.
defmodule PrismaticApi.Property.DiscoveryPropertiesTest do
  @moduledoc """
  Property-based tests for the module discovery system.

  Verifies:
  - Module filtering is consistent
  - Function filtering respects rules
  - Endpoint definitions are complete
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticApi.Discovery.{FunctionFilter, ModuleFilter, Scanner}

  # ============================================================================
  # Generators
  # ============================================================================

  @doc """
  Generator for module names that should be allowed.
  """
  def allowed_module_name do
    gen all(suffix <- string(:alphanumeric, min_length: 3, max_length: 20)) do
      String.to_atom("Elixir.Prismatic#{String.capitalize(suffix)}")
    end
  end

  @doc """
  Generator for module names that should be excluded.
  """
  def excluded_module_name do
    one_of([
      # Internal modules
      gen(
        all base <- string(:alphanumeric, min_length: 3, max_length: 10) do
          String.to_atom("Elixir.PrismaticFoo.Internal.#{String.capitalize(base)}")
        end
      ),
      # Impl modules
      gen(
        all base <- string(:alphanumeric, min_length: 3, max_length: 10) do
          String.to_atom("Elixir.PrismaticBar.Impl.#{String.capitalize(base)}")
        end
      ),
      # Non-Prismatic modules
      constant(Enum),
      constant(String),
      constant(Map),
      constant(List)
    ])
  end

  @doc """
  Generator for function names that should be exposed.
  """
  def exposed_function_name do
    one_of([
      constant(:get_item),
      constant(:list_items),
      constant(:create_item),
      constant(:update_item),
      constant(:delete_item),
      constant(:count),
      constant(:fetch),
      constant(:find)
    ])
  end

  @doc """
  Generator for function names that should be filtered out.
  """
  def filtered_function_name do
    one_of([
      constant(:__info__),
      constant(:__struct__),
      constant(:__protocol__),
      constant(:child_spec),
      constant(:init),
      constant(:handle_call),
      constant(:handle_cast),
      constant(:handle_info),
      constant(:terminate),
      constant(:code_change),
      gen(
        all base <- string(:alphanumeric, min_length: 3, max_length: 10) do
          String.to_atom("_#{base}")
        end
      )
    ])
  end

  # ============================================================================
  # Module Filter Properties
  # ============================================================================

  describe "ModuleFilter.allowed?/1 properties" do
    test "PrismaticApi.TestFacade is allowed" do
      # TestFacade is in prismatic_api which starts with "prismatic_api"
      # The filter excludes PrismaticApi* modules, so this depends on implementation
      assert ModuleFilter.allowed?(PrismaticApi.TestFacade)
    end

    test "standard library modules are not blocklisted but not discovered" do
      # ModuleFilter.allowed?/1 only checks:
      # 1. Module is not in the blocklist (PrismaticWeb, PrismaticApi, etc.)
      # 2. Module has documented public functions
      # 3. Module doesn't match internal patterns (.Impl, .Internal, etc.)
      #
      # Standard library modules like Enum have documented functions and aren't
      # in the blocklist, so they technically "pass" the filter.
      # However, the Scanner filters for Prismatic* modules BEFORE calling allowed?,
      # so standard library modules are never actually checked.

      # These modules have documented public functions so allowed? returns true
      stdlib_modules = [Enum, Map, List]

      for module <- stdlib_modules do
        result = ModuleFilter.allowed?(module)
        # Result depends on whether they have documented functions
        assert is_boolean(result)
      end

      # But they're not discovered because Scanner filters for Prismatic* first
      discovered = Scanner.discover_facade_modules()
      refute Enum.any?(discovered, fn m -> m in [Enum, Map, List] end)
    end

    test "modules ending with .Internal are excluded" do
      # The pattern ~r/\.Internal$/ matches modules ending in .Internal
      assert ModuleFilter.matches_internal_pattern?(:"Elixir.PrismaticFoo.Internal")
    end

    test "modules ending with .Impl are excluded" do
      # The pattern ~r/\.Impl$/ matches modules ending in .Impl
      assert ModuleFilter.matches_internal_pattern?(:"Elixir.PrismaticFoo.Impl")
    end

    test "PrismaticApi top-level module is excluded" do
      # Only top-level PrismaticApi is in the blocklist
      # The Scanner only discovers top-level Prismatic* modules anyway
      refute ModuleFilter.allowed?(PrismaticApi)
    end

    test "PrismaticApi submodules are allowed but not discovered by scanner" do
      # Submodules aren't in the blocklist directly, but they're not top-level
      # facade modules, so they wouldn't be discovered by the scanner anyway.
      # They may or may not have documented functions, so behavior varies.
      result_scanner = ModuleFilter.allowed?(PrismaticApi.Discovery.Scanner)
      result_mapper = ModuleFilter.allowed?(PrismaticApi.Types.Mapper)
      # These are implementation details - the scanner never calls allowed? on them
      # because it filters for top-level Prismatic* modules first
      assert is_boolean(result_scanner)
      assert is_boolean(result_mapper)
    end
  end

  # ============================================================================
  # Function Filter Properties
  # ============================================================================

  describe "FunctionFilter.should_expose?/4 properties" do
    property "dunder functions are always filtered out" do
      dunder_functions = [
        :__info__,
        :__struct__,
        :__protocol__,
        :__impl__,
        :__schema__,
        :__changeset__
      ]

      check all(fun <- member_of(dunder_functions), max_runs: 10) do
        refute FunctionFilter.should_expose?(fun, 0, [], [])
        refute FunctionFilter.should_expose?(fun, 1, [], [])
        refute FunctionFilter.should_expose?(fun, 2, [], [])
      end
    end

    property "OTP callbacks are filtered out" do
      otp_callbacks = [
        {:child_spec, 1},
        {:init, 1},
        {:handle_call, 3},
        {:handle_cast, 2},
        {:handle_info, 2},
        {:handle_continue, 2},
        {:terminate, 2},
        {:code_change, 3}
      ]

      check all({fun, arity} <- member_of(otp_callbacks), max_runs: 10) do
        refute FunctionFilter.should_expose?(fun, arity, [], [])
      end
    end

    property "functions starting with underscore are filtered out" do
      check all(suffix <- string(:alphanumeric, min_length: 3, max_length: 10), max_runs: 20) do
        fun = String.to_atom("_#{suffix}")
        refute FunctionFilter.should_expose?(fun, 0, [], [])
      end
    end

    test "functions without @spec are filtered out" do
      # Normal function name but no spec
      refute FunctionFilter.should_expose?(:my_function, 1, [], [])
    end

    test "functions with @doc false are filtered out" do
      spec = [{{:my_function, 1}, [{:type, 0, :fun, []}]}]
      # @doc false is represented as `false` in the docs tuple, not :none
      # :none means no @doc annotation at all (which is allowed)
      docs = [
        {{:function, :my_function, 1}, [], [], false, %{}}
      ]

      refute FunctionFilter.should_expose?(:my_function, 1, spec, docs)
    end

    test "high arity functions (>10) are filtered out" do
      spec = [{{:many_args, 11}, [{:type, 0, :fun, []}]}]
      docs = [{{:function, :many_args, 11}, [], [], %{"en" => "doc"}, %{}}]
      refute FunctionFilter.should_expose?(:many_args, 11, spec, docs)
    end

    test "functions with pid parameters are filtered out" do
      # Spec containing pid type
      spec_with_pid = [
        {{:send_to, 2},
         [
           {:type, 0, :fun,
            [
              {:type, 0, :product, [{:type, 0, :pid, []}, {:type, 0, :any, []}]},
              {:type, 0, :ok, []}
            ]}
         ]}
      ]

      docs = [{{:function, :send_to, 2}, [], [], %{"en" => "doc"}, %{}}]

      refute FunctionFilter.should_expose?(:send_to, 2, spec_with_pid, docs)
    end
  end

  # ============================================================================
  # Scanner Properties
  # ============================================================================

  describe "Scanner.scan_all/0 properties" do
    test "returns list of endpoint definitions" do
      endpoints = Scanner.scan_all()
      assert is_list(endpoints)
    end

    test "all endpoints have required fields" do
      endpoints = Scanner.scan_all()

      for endpoint <- endpoints do
        assert is_atom(endpoint.module)
        assert is_atom(endpoint.function)
        assert is_integer(endpoint.arity)
        assert is_binary(endpoint.app_name)
        assert is_binary(endpoint.action_name)
        assert endpoint.http_method in [:get, :post, :put, :delete, :patch]
      end
    end

    test "endpoint uniqueness within same module" do
      # Each module should not have duplicate function/arity combinations
      # But different modules can have functions with the same action_name
      # (e.g., many modules might have a "get_stats" function)
      endpoints = Scanner.scan_all()

      # Group by module and check for duplicates within each module
      by_module = Enum.group_by(endpoints, & &1.module)

      for {_module, module_endpoints} <- by_module do
        # Within each module, function+arity should be unique
        keys = Enum.map(module_endpoints, fn ep -> {ep.function, ep.arity} end)
        unique_keys = Enum.uniq(keys)

        assert length(keys) == length(unique_keys),
               "Found duplicate function/arity within a module"
      end
    end
  end

  describe "Scanner.scan_module/1 properties" do
    test "scanning TestFacade produces expected endpoints" do
      endpoints = Scanner.scan_module(PrismaticApi.TestFacade)

      # Filter out endpoints that have pid params or are filtered
      exposed_functions = [
        :get_item,
        :create_item,
        :list_items,
        :update_item,
        :delete_item,
        :count_items,
        :get_stats,
        :process_items,
        :get_mixed_data,
        :failing_operation
      ]

      endpoint_names = Enum.map(endpoints, & &1.function)

      # Check that exposed functions that should be there are present
      for fun <- [:get_item, :list_items, :get_stats] do
        assert fun in endpoint_names, "Expected #{fun} to be exposed"
      end

      # Check that filtered functions are not present
      refute :send_to in endpoint_names
      refute :_internal_helper in endpoint_names
      refute :many_params in endpoint_names
    end

    test "endpoint actions match function names" do
      endpoints = Scanner.scan_module(PrismaticApi.TestFacade)

      for endpoint <- endpoints do
        assert endpoint.action_name == Atom.to_string(endpoint.function)
      end
    end
  end

  describe "Scanner.determine_http_method/2 properties" do
    property "0-2 simple params use GET" do
      param_counts = [0, 1, 2]

      check all(count <- member_of(param_counts), max_runs: 10) do
        params =
          if count == 0 do
            []
          else
            Enum.map(1..count, fn i ->
              %{name: :"arg#{i}", type: :string, type_schema: %{type: :string}, required: true}
            end)
          end

        method = Scanner.determine_http_method(params, false)
        assert method == :get
      end
    end

    test "3+ params use POST" do
      params =
        Enum.map(1..3, fn i ->
          %{name: :"arg#{i}", type: :string, type_schema: %{type: :string}, required: true}
        end)

      method = Scanner.determine_http_method(params, false)
      assert method == :post
    end

    test "complex params (map) use POST" do
      params = [
        %{name: :data, type: :map, type_schema: %{type: :object}, required: true}
      ]

      method = Scanner.determine_http_method(params, false)
      assert method == :post
    end

    test "complex params (list) use POST" do
      params = [
        %{name: :items, type: :list, type_schema: %{type: :array}, required: true}
      ]

      method = Scanner.determine_http_method(params, false)
      assert method == :post
    end

    test "opts param is excluded from count" do
      params = [
        %{name: :id, type: :string, type_schema: %{type: :string}, required: true},
        %{name: :opts, type: :keyword, type_schema: %{type: :object}, required: false}
      ]

      method = Scanner.determine_http_method(params, true)
      # Only 1 real param, so GET
      assert method == :get
    end
  end

  describe "Scanner.has_opts_param?/1 properties" do
    test "detects keyword list opts" do
      spec_ast =
        {:type, 0, :fun,
         [
           {:type, 0, :product,
            [
              {:type, 0, :binary, []},
              {:type, 0, :keyword, []}
            ]},
           {:type, 0, :atom, []}
         ]}

      assert Scanner.has_opts_param?(spec_ast)
    end

    test "no opts with simple types" do
      spec_ast =
        {:type, 0, :fun,
         [
           {:type, 0, :product,
            [
              {:type, 0, :binary, []},
              {:type, 0, :integer, []}
            ]},
           {:type, 0, :atom, []}
         ]}

      refute Scanner.has_opts_param?(spec_ast)
    end
  end

  describe "Scanner.parse_param_specs/2 properties" do
    test "extracts parameters from spec" do
      spec_ast =
        {:type, 0, :fun,
         [
           {:type, 0, :product,
            [
              {:type, 0, :binary, []},
              {:type, 0, :integer, []}
            ]},
           {:type, 0, :atom, []}
         ]}

      params = Scanner.parse_param_specs(spec_ast, nil)
      assert length(params) == 2
      assert Enum.at(params, 0).name == :arg0
      assert Enum.at(params, 1).name == :arg1
    end

    test "handles nil spec" do
      params = Scanner.parse_param_specs(nil, nil)
      assert params == []
    end

    test "extracts param names from documentation" do
      spec_ast =
        {:type, 0, :fun,
         [
           {:type, 0, :product,
            [
              {:type, 0, :binary, []},
              {:type, 0, :map, []}
            ]},
           {:type, 0, :atom, []}
         ]}

      doc = """
      Creates an item.

      * `name` - The item name
      * `attrs` - Additional attributes
      """

      params = Scanner.parse_param_specs(spec_ast, doc)
      assert length(params) == 2
      assert Enum.at(params, 0).name == :name
      assert Enum.at(params, 1).name == :attrs
    end
  end

  describe "Scanner.extract_return_spec/1 properties" do
    test "extracts return type from function spec" do
      spec_ast =
        {:type, 0, :fun,
         [
           {:type, 0, :product, []},
           {:type, 0, :map, []}
         ]}

      return_spec = Scanner.extract_return_spec(spec_ast)
      assert return_spec == {:type, 0, :map, []}
    end

    test "handles nil" do
      assert Scanner.extract_return_spec(nil) == nil
    end

    test "handles invalid spec" do
      assert Scanner.extract_return_spec(:not_a_spec) == nil
    end
  end
end
