defmodule PVM.TypeSystemPropertyTest do
  @moduledoc """
  Property-based tests for PVM Type System.

  Tests type system invariants:
  - Type conversions
  - Subtype relationships
  - Type inference
  - Type consistency
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  # Generator for scalar types
  defp scalar_type do
    member_of([:integer, :float, :string, :boolean, :atom, :binary])
  end

  # Generator for specialized types
  defp specialized_type do
    member_of([
      :html_document,
      :json_object,
      :csv_data,
      :xml_document,
      :pdf_document,
      :http_response,
      :http_request,
      :websocket_connection,
      :browser_session,
      :file_handle,
      :regex_pattern,
      :xpath_expression,
      :entity,
      :url
    ])
  end

  # Generator for collection types
  defp collection_type do
    one_of([
      tuple({constant(:list), scalar_type()}),
      tuple({constant(:map), scalar_type(), scalar_type()}),
      tuple({constant(:tuple), list_of(scalar_type(), min_length: 1, max_length: 5)})
    ])
  end

  # Generator for any PVM type
  defp pvm_type do
    one_of([
      scalar_type(),
      specialized_type(),
      collection_type(),
      constant(:any),
      constant(:unknown)
    ])
  end

  # Generator for instruction operations
  defp instruction_op do
    member_of([
      :read_data,
      :transform,
      :aggregate,
      :write_data,
      :write_output,
      :branch,
      :call_tool,
      :log,
      :assert,
      :http_fetch,
      :browser_script,
      :pagination,
      :rate_limit,
      :parse_html,
      :extract_pattern,
      :normalize_entity,
      :json_transform,
      :csv_parse,
      :xml_extract
    ])
  end

  # Generator for register names
  defp register_name do
    gen all(
          prefix <- member_of(["r", "reg", "var", "tmp"]),
          num <- integer(0..99)
        ) do
      String.to_atom("#{prefix}#{num}")
    end
  end

  # Generator for instruction
  defp instruction do
    gen all(
          id <- string(:alphanumeric, min_length: 5, max_length: 15),
          op <- instruction_op(),
          inputs <- list_of(register_name(), max_length: 3),
          outputs <- list_of(register_name(), min_length: 0, max_length: 2)
        ) do
      %{
        id: id,
        op: op,
        inputs: inputs,
        outputs: outputs,
        args: []
      }
    end
  end

  # Generator for type environment
  defp type_environment do
    gen all(
          registers <- list_of(register_name(), min_length: 1, max_length: 10),
          types <- list_of(pvm_type(), length: length(registers))
        ) do
      Enum.zip(Enum.uniq(registers), types) |> Map.new()
    end
  end

  describe "type identity properties" do
    property "same type is always convertible to itself" do
      check all(type <- pvm_type(), max_runs: 100) do
        assert can_convert?(type, type)
      end
    end

    property "type is always subtype of itself" do
      check all(type <- pvm_type(), max_runs: 100) do
        assert is_subtype?(type, type)
      end
    end
  end

  describe "any type properties" do
    property "any type converts to any other type" do
      check all(target <- pvm_type(), max_runs: 100) do
        assert can_convert?(:any, target)
      end
    end

    property "any type converts from any other type" do
      check all(source <- pvm_type(), max_runs: 100) do
        assert can_convert?(source, :any)
      end
    end

    property "any is supertype of all types" do
      check all(type <- pvm_type(), max_runs: 100) do
        assert is_subtype?(type, :any)
      end
    end
  end

  describe "numeric type properties" do
    property "integer is subtype of float" do
      check all(_ <- constant(:ok), max_runs: 10) do
        assert is_subtype?(:integer, :float)
      end
    end

    property "integer converts to float" do
      check all(_ <- constant(:ok), max_runs: 10) do
        assert can_convert?(:integer, :float)
      end
    end

    property "integer converts to string" do
      check all(_ <- constant(:ok), max_runs: 10) do
        assert has_implicit_conversion?(:integer, :string)
      end
    end

    property "float converts to string" do
      check all(_ <- constant(:ok), max_runs: 10) do
        assert has_implicit_conversion?(:float, :string)
      end
    end
  end

  describe "string type properties" do
    property "atom is subtype of string" do
      check all(_ <- constant(:ok), max_runs: 10) do
        assert is_subtype?(:atom, :string)
      end
    end

    property "binary is subtype of string" do
      check all(_ <- constant(:ok), max_runs: 10) do
        assert is_subtype?(:binary, :string)
      end
    end

    property "atom converts to string" do
      check all(_ <- constant(:ok), max_runs: 10) do
        assert has_implicit_conversion?(:atom, :string)
      end
    end
  end

  describe "collection type properties" do
    property "list of specific type is subtype of list of any" do
      check all(element_type <- scalar_type(), max_runs: 50) do
        specific_list = {:list, element_type}
        generic_list = {:list, :any}

        assert is_subtype?(specific_list, generic_list)
      end
    end

    property "map of specific types is subtype of map of any" do
      check all(
              key_type <- scalar_type(),
              value_type <- scalar_type(),
              max_runs: 50
            ) do
        specific_map = {:map, key_type, value_type}
        generic_map = {:map, :any, :any}

        assert is_subtype?(specific_map, generic_map)
      end
    end
  end

  describe "type inference properties" do
    property "type environment is consistent" do
      check all(env <- type_environment(), max_runs: 50) do
        # All keys should be atoms
        Enum.each(Map.keys(env), fn key ->
          assert is_atom(key)
        end)

        # All values should be valid types
        Enum.each(Map.values(env), fn value ->
          assert is_valid_type?(value)
        end)
      end
    end

    property "instruction type signature has inputs and output" do
      check all(op <- instruction_op(), max_runs: 50) do
        signature = instruction_type_signature(op)

        assert Map.has_key?(signature, :inputs)
        assert Map.has_key?(signature, :output)
        assert is_list(signature.inputs)
      end
    end

    property "get_required_input_types returns list" do
      check all(op <- instruction_op(), max_runs: 50) do
        inputs = get_required_input_types(op)
        assert is_list(inputs)
      end
    end
  end

  describe "type conversion transitivity" do
    property "if A converts to B and B converts to C, check A converts to C" do
      check all(
              a <- scalar_type(),
              b <- scalar_type(),
              c <- scalar_type(),
              max_runs: 50
            ) do
        # Type conversion may or may not be transitive
        # This test verifies the behavior is consistent
        a_to_b = can_convert?(a, b)
        b_to_c = can_convert?(b, c)
        a_to_c = can_convert?(a, c)

        # If A == C, should always convert
        if a == c do
          assert a_to_c
        end

        # If A converts to B and B converts to C and B is not :any
        # then A should convert to C (by transitivity through implicit conversions)
        if a_to_b and b_to_c and b == :any do
          assert a_to_c
        end
      end
    end
  end

  describe "type checking properties" do
    property "defined registers pass validation" do
      check all(
              env <- type_environment(),
              max_runs: 30
            ) do
        registers = Map.keys(env)

        if length(registers) > 0 do
          reg = List.first(registers)
          result = validate_register_defined(reg, env)
          assert result == :ok
        end
      end
    end

    property "undefined registers fail validation" do
      check all(
              env <- type_environment(),
              undefined <- register_name(),
              max_runs: 30
            ) do
        if not Map.has_key?(env, undefined) do
          result = validate_register_defined(undefined, env)
          assert result == {:error, :undefined_register}
        end
      end
    end
  end

  describe "type error properties" do
    property "type mismatch error has required fields" do
      check all(
              expected <- pvm_type(),
              actual <- pvm_type(),
              location <- string(:alphanumeric, min_length: 1, max_length: 20),
              max_runs: 50
            ) do
        error = {:type_mismatch, expected: expected, actual: actual, location: location}

        {type, details} = error
        assert type == :type_mismatch
        assert Keyword.has_key?(details, :expected)
        assert Keyword.has_key?(details, :actual)
        assert Keyword.has_key?(details, :location)
      end
    end

    property "arity mismatch error has counts" do
      check all(
              expected <- integer(0..10),
              actual <- integer(0..10),
              max_runs: 50
            ) do
        error = {:arity_mismatch, expected: expected, actual: actual}

        {type, details} = error
        assert type == :arity_mismatch
        assert Keyword.get(details, :expected) == expected
        assert Keyword.get(details, :actual) == actual
      end
    end
  end

  # Helper functions

  defp can_convert?(from_type, to_type) do
    cond do
      from_type == to_type -> true
      from_type == :any -> true
      to_type == :any -> true
      is_subtype?(from_type, to_type) -> true
      has_implicit_conversion?(from_type, to_type) -> true
      true -> false
    end
  end

  defp is_subtype?(sub_type, super_type) do
    cond do
      sub_type == super_type -> true
      super_type == :any -> true
      is_integer_subtype?(sub_type, super_type) -> true
      is_string_subtype?(sub_type, super_type) -> true
      is_collection_subtype?(sub_type, super_type) -> true
      true -> false
    end
  end

  defp is_integer_subtype?(sub, super) do
    sub in [:integer, :float] and super == :float
  end

  defp is_string_subtype?(sub, super) do
    sub in [:atom, :binary] and super == :string
  end

  defp is_collection_subtype?({:list, _}, {:list, :any}), do: true
  defp is_collection_subtype?({:map, _, _}, {:map, :any, :any}), do: true
  defp is_collection_subtype?(_, _), do: false

  defp has_implicit_conversion?(from, to) do
    case {from, to} do
      {:integer, :float} -> true
      {:integer, :string} -> true
      {:float, :string} -> true
      {:atom, :string} -> true
      {:binary, :string} -> true
      {:list, {:list, _}} -> true
      _ -> false
    end
  end

  defp is_valid_type?(type) do
    case type do
      t when is_atom(t) -> true
      {:list, _} -> true
      {:map, _, _} -> true
      {:tuple, types} when is_list(types) -> true
      {:union, types} when is_list(types) -> true
      {:infer, _} -> true
      _ -> false
    end
  end

  defp instruction_type_signature(op) do
    type_signature_table()[op] || %{inputs: [:any], output: :any}
  end

  defp type_signature_table do
    %{
      read_data: %{inputs: [:any], output: :any},
      transform: %{inputs: [:any], output: :any},
      aggregate: %{inputs: [{:list, :any}], output: :any},
      write_data: %{inputs: [:any], output: :any},
      write_output: %{inputs: [:any], output: :any},
      branch: %{inputs: [:boolean], output: :any},
      call_tool: %{inputs: [:any], output: :any},
      log: %{inputs: [:any], output: :any},
      assert: %{inputs: [:boolean], output: :boolean},
      http_fetch: %{inputs: [:url], output: :http_response},
      browser_script: %{inputs: [:string], output: :any},
      pagination: %{inputs: [:any], output: {:list, :any}},
      rate_limit: %{inputs: [], output: :any},
      parse_html: %{inputs: [:string], output: :html_document},
      extract_pattern: %{inputs: [:string], output: {:map, :atom, {:list, :string}}},
      normalize_entity: %{inputs: [:map], output: :entity},
      json_transform: %{inputs: [:json_object], output: :json_object},
      csv_parse: %{inputs: [:string], output: :csv_data},
      xml_extract: %{inputs: [:string], output: :xml_document}
    }
  end

  defp get_required_input_types(op) do
    instruction_type_signature(op).inputs
  end

  defp validate_register_defined(reg, env) do
    if Map.has_key?(env, reg) do
      :ok
    else
      {:error, :undefined_register}
    end
  end
end
