defmodule Prismatic.MCP.CategoryToolsContract do
  @moduledoc """
  Reusable contract assertions for category-tool modules.

  Every category-tool module (ObserveTools, SearchTools, MemoryTools,
  ActTools, VerifyTools, OperateTools, ReasonTools) follows the same
  shape: a single `tool_specs/0` returning a map of `%ToolSpec{}`
  keyed by tool name, plus one public handler function per tool.

  Use this in a category test by:

      defmodule Prismatic.MCP.SearchToolsTest do
        use ExUnit.Case, async: true

        require Prismatic.MCP.CategoryToolsContract
        Prismatic.MCP.CategoryToolsContract.contract_for(
          Prismatic.MCP.SearchTools,
          :search,
          ["search.code", "search.files"],
          "mcp:search"
        )
      end

  The macro generates a `describe "category-tools contract"` block
  with three high-level assertions backed by runtime helpers that
  perform the actual structural checks (kept out of the macro to
  preserve a low cyclomatic complexity score on the macro itself).
  """

  alias Prismatic.MCP.ToolSpec

  defmacro contract_for(module, expected_category, expected_tool_names, expected_auth_scope) do
    quote bind_quoted: [
            module: module,
            expected_category: expected_category,
            expected_tool_names: expected_tool_names,
            expected_auth_scope: expected_auth_scope
          ] do
      describe "#{inspect(module)} contract" do
        @category_module module
        @expected_category expected_category
        @expected_tool_names expected_tool_names
        @expected_auth_scope expected_auth_scope

        test "tool_specs/0 returns a non-empty map" do
          Prismatic.MCP.CategoryToolsContract.assert_tool_specs_non_empty(@category_module)
        end

        test "tool_specs/0 contains every expected tool" do
          Prismatic.MCP.CategoryToolsContract.assert_tool_names_present(
            @category_module,
            @expected_tool_names
          )
        end

        test "every spec satisfies the structural contract" do
          Prismatic.MCP.CategoryToolsContract.assert_specs_structurally_valid(
            @category_module,
            @expected_category,
            @expected_auth_scope
          )
        end
      end
    end
  end

  @doc """
  Runtime assertion helper — tool_specs/0 returns a non-empty map.
  """
  def assert_tool_specs_non_empty(module) do
    import ExUnit.Assertions

    specs = apply(module, :tool_specs, [])
    assert is_map(specs), "#{inspect(module)}.tool_specs/0 must return a map"
    assert map_size(specs) > 0, "#{inspect(module)} contributes zero tools"
  end

  @doc """
  Runtime assertion helper — every expected tool name is in the spec map.
  """
  def assert_tool_names_present(module, expected_names) do
    import ExUnit.Assertions

    specs = apply(module, :tool_specs, [])

    for name <- expected_names do
      assert Map.has_key?(specs, name), "Missing tool: #{name}"
    end
  end

  @doc """
  Runtime assertion helper — every spec satisfies the canonical contract.
  """
  def assert_specs_structurally_valid(module, expected_category, expected_auth_scope) do
    import ExUnit.Assertions

    for {name, spec} <- apply(module, :tool_specs, []) do
      assert %ToolSpec{} = spec, "#{name} is not a ToolSpec struct"
      assert spec.name == name, "#{name} mismatched name field"

      assert spec.taxonomy_category == expected_category,
             "#{name} taxonomy_category #{inspect(spec.taxonomy_category)} != #{expected_category}"

      assert spec.auth_scope == expected_auth_scope,
             "#{name} auth_scope #{spec.auth_scope} != #{expected_auth_scope}"

      assert is_function(spec.handler) or is_tuple(spec.handler),
             "#{name} has no callable handler"

      assert is_map(spec.input_schema), "#{name} input_schema is not a map"
      assert spec.input_schema["type"] == "object", "#{name} input_schema.type != 'object'"
      assert is_integer(spec.timeout_ms) and spec.timeout_ms > 0, "#{name} invalid timeout_ms"
      assert is_binary(spec.summary) and spec.summary != "", "#{name} empty summary"
      assert String.contains?(name, "."), "#{name} does not follow category.action"
    end
  end
end
