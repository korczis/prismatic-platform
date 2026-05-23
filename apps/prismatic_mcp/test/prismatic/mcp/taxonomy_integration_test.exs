defmodule Prismatic.MCP.TaxonomyIntegrationTest do
  @moduledoc """
  Integration tests for the complete MCP tool surface.

  Validates that Foundation 17 tools and the seven-category taxonomy
  modules (observe, search, memory, act, verify, operate, reason)
  integrate cleanly through `Foundation.all_tool_specs/0` without
  naming conflicts, scope drift, or routing collisions.

  Category modules implemented in parallel are detected at runtime —
  missing modules are reported but not treated as failures. Once a
  category module is implemented and registered, its tools are
  automatically exercised by the contract assertions below.
  """

  use ExUnit.Case, async: true

  alias Prismatic.MCP.{Foundation, SecurityPolicy, Taxonomy, ToolRegistry, ToolSpec}

  # Module names stored as strings to defer compile-time resolution.
  # Category modules being implemented in parallel may not exist yet —
  # the integration layer detects them via Code.ensure_loaded? at
  # runtime and reports missing modules without failing the build.
  @category_module_names [
    {"Elixir.Prismatic.MCP.ObserveTools", :observe},
    {"Elixir.Prismatic.MCP.SearchTools", :search},
    {"Elixir.Prismatic.MCP.MemoryTools", :memory},
    {"Elixir.Prismatic.MCP.ActTools", :act},
    {"Elixir.Prismatic.MCP.VerifyTools", :verify},
    {"Elixir.Prismatic.MCP.OperateTools", :operate},
    {"Elixir.Prismatic.MCP.ReasonTools", :reason}
  ]

  defp category_modules do
    Enum.map(@category_module_names, fn {name, cat} -> {String.to_atom(name), cat} end)
  end

  describe "Foundation.all_tool_specs/0 integration" do
    test "returns at least the 17 Foundation tools" do
      specs = Foundation.all_tool_specs()
      assert map_size(specs) >= 17
    end

    test "includes every Foundation tool by name" do
      specs = Foundation.all_tool_specs()

      foundation_names = [
        "platform.describe",
        "runtime.health",
        "app.list",
        "dependency.trace",
        "compile.check",
        "credo.check",
        "test.run",
        "session_context.get",
        "blackboard.read",
        "blackboard.write",
        "agent.discover",
        "agent.route",
        "file.read",
        "file.write",
        "file.edit",
        "search.glob",
        "search.grep"
      ]

      for name <- foundation_names do
        assert Map.has_key?(specs, name), "Foundation tool missing: #{name}"
      end
    end

    test "Foundation tools win on name collisions" do
      # If a category module ever defined e.g. observe.something that
      # collided with a Foundation name, the Foundation version wins.
      foundation = Foundation.tool_specs()
      merged = Foundation.all_tool_specs()

      for {name, foundation_spec} <- foundation do
        assert merged[name] == foundation_spec,
               "Foundation tool #{name} was overridden by a category module"
      end
    end

    test "no nil specs in merged surface" do
      specs = Foundation.all_tool_specs()

      for {name, spec} <- specs do
        assert spec != nil, "Tool #{name} has nil spec"
        assert %ToolSpec{} = spec
      end
    end

    test "every tool has a valid taxonomy category or nil" do
      valid = [:observe, :search, :memory, :act, :verify, :operate, :reason, nil]
      specs = Foundation.all_tool_specs()

      for {name, spec} <- specs do
        assert spec.taxonomy_category in valid,
               "Tool #{name} has invalid taxonomy_category: #{inspect(spec.taxonomy_category)}"
      end
    end
  end

  describe "category-tool manifest" do
    test "manifest reports loaded and missing modules" do
      manifest = Foundation.category_module_manifest()

      assert is_map(manifest.loaded)
      assert is_list(manifest.missing)
      assert is_integer(manifest.total_category_tools)
      assert manifest.foundation_tools == 17
      assert manifest.total_tools >= 17
    end

    test "ObserveTools is detected when loaded" do
      manifest = Foundation.category_module_manifest()
      observe_mod = String.to_atom("Elixir.Prismatic.MCP.ObserveTools")

      if Code.ensure_loaded?(observe_mod) do
        assert Map.has_key?(manifest.loaded, observe_mod),
               "ObserveTools is compiled but missing from manifest.loaded"
      end
    end

    test "expected_category_modules/0 lists all seven categories" do
      modules = Foundation.expected_category_modules()
      assert length(modules) == 7

      expected =
        Enum.map(@category_module_names, fn {name, _cat} -> String.to_atom(name) end)

      for mod <- expected do
        assert mod in modules, "Missing expected category module: #{inspect(mod)}"
      end
    end
  end

  describe "tool-name uniqueness across full surface" do
    test "no duplicate tool names across Foundation and category modules" do
      foundation_names = Foundation.tool_specs() |> Map.keys() |> MapSet.new()

      category_names =
        category_modules()
        |> Enum.flat_map(fn {mod, _cat} ->
          if Code.ensure_loaded?(mod) and function_exported?(mod, :tool_specs, 0) do
            Map.keys(apply(mod, :tool_specs, []))
          else
            []
          end
        end)

      # Within categories
      assert length(category_names) == length(Enum.uniq(category_names)),
             "Duplicate tool names across category modules"

      # Across categories vs Foundation — Foundation always wins, but report drift
      collisions =
        category_names
        |> Enum.filter(&MapSet.member?(foundation_names, &1))

      assert collisions == [],
             "Category modules collide with Foundation tools: #{inspect(collisions)}"
    end

    test "no duplicate within Foundation 17" do
      names = Foundation.tool_specs() |> Map.keys()
      assert length(names) == length(Enum.uniq(names))
    end
  end

  describe "category module contract — applied to every loaded module" do
    test "every loaded category module satisfies the contract" do
      # Resolved at runtime to avoid compile-time references to modules
      # that have not yet been implemented in parallel work-streams.
      loaded =
        category_modules()
        |> Enum.filter(fn {mod, _cat} ->
          Code.ensure_loaded?(mod) and function_exported?(mod, :tool_specs, 0)
        end)

      assert loaded != [],
             "Expected at least ObserveTools to be loaded, but found no category modules"

      for {mod, expected_category} <- loaded do
        specs = apply(mod, :tool_specs, [])

        assert is_map(specs), "#{inspect(mod)}.tool_specs/0 must return a map"
        assert map_size(specs) > 0, "#{inspect(mod)} contributes zero tools"

        for {name, spec} <- specs do
          assert is_binary(name), "Tool name must be a string"
          assert String.contains?(name, "."), "Tool name must follow category.action: #{name}"

          assert %ToolSpec{} = spec,
                 "#{name} is not a ToolSpec struct"

          assert spec.name == name,
                 "Map key #{name} does not match spec.name #{spec.name}"

          assert spec.taxonomy_category == expected_category,
                 "#{name} has taxonomy_category #{inspect(spec.taxonomy_category)}, expected #{expected_category}"

          assert is_binary(spec.auth_scope) and spec.auth_scope != ""
          assert is_integer(spec.timeout_ms) and spec.timeout_ms > 0
          assert is_map(spec.input_schema)
          assert is_function(spec.handler) or is_tuple(spec.handler)
        end
      end
    end
  end

  describe "ToolRegistry integration with merged surface" do
    test "register_tool_batch handles the full merged surface" do
      specs = Foundation.all_tool_specs() |> Map.values() |> Enum.map(&spec_to_registry_tool/1)

      registry = ToolRegistry.new()
      populated = ToolRegistry.register_tool_batch(registry, specs)

      assert ToolRegistry.count(populated) == length(specs)
    end

    test "get_tools_by_category returns the right category" do
      specs = Foundation.all_tool_specs() |> Map.values() |> Enum.map(&spec_to_registry_tool/1)
      registry = ToolRegistry.new() |> ToolRegistry.register_tool_batch(specs)

      observe_tools = ToolRegistry.get_tools_by_category(registry, :observe)
      # platform/runtime/session.context.get at minimum
      assert length(observe_tools) >= 3

      for tool <- observe_tools do
        assert tool.taxonomy_category == :observe
      end
    end

    test "taxonomy summary returns counts per category" do
      specs = Foundation.all_tool_specs() |> Map.values() |> Enum.map(&spec_to_registry_tool/1)
      registry = ToolRegistry.new() |> ToolRegistry.register_tool_batch(specs)

      summary = ToolRegistry.get_taxonomy_summary(registry)
      assert is_integer(summary.total_tools)
      assert summary.total_tools >= 17

      for {cat, count} <- summary.taxonomy_categories do
        assert cat in [:observe, :search, :memory, :act, :verify, :operate, :reason]
        assert is_integer(count) and count >= 0
      end
    end
  end

  describe "Taxonomy module contract alignment" do
    test "every Foundation tool maps to a taxonomy category" do
      foundation_names = Foundation.tool_specs() |> Map.keys()

      for name <- foundation_names do
        # Either via Taxonomy.foundation_tool_category or via spec.taxonomy_category
        spec = Foundation.tool_specs()[name]

        case Taxonomy.foundation_tool_category(name) do
          {:ok, taxonomy_cat} ->
            assert spec.taxonomy_category == taxonomy_cat,
                   "Mismatch for #{name}: Taxonomy says #{taxonomy_cat}, spec says #{spec.taxonomy_category}"

          {:error, :not_found} ->
            # Allowed: spec may infer category directly
            assert spec.taxonomy_category in [
                     :observe,
                     :search,
                     :memory,
                     :act,
                     :verify,
                     :operate,
                     :reason
                   ]
        end
      end
    end

    test "every category has tool_spec_defaults" do
      for cat <- [:observe, :search, :memory, :act, :verify, :operate, :reason] do
        defaults = Taxonomy.tool_spec_defaults(cat)
        assert is_map(defaults)
        assert Map.has_key?(defaults, :auth_scope)
        assert Map.has_key?(defaults, :timeout_ms)
        assert Map.has_key?(defaults, :read_only?)
      end
    end
  end

  describe "security policy applies to every tool" do
    test "every tool can be risk-classified" do
      specs = Foundation.all_tool_specs()
      # classify_risk_level/1 currently returns one of these three for
      # tool-spec inputs (administrative is reserved for scope-driven
      # checks, not spec-classification).
      valid_risks = [:read_only, :mutation, :dangerous]

      for {name, spec} <- specs do
        risk = SecurityPolicy.classify_risk_level(spec)

        assert risk in valid_risks,
               "Tool #{name} produced invalid risk level: #{inspect(risk)}"
      end
    end

    test "read-only tools classify as :read_only when not dangerous" do
      specs = Foundation.all_tool_specs()

      for {name, spec} <- specs do
        if spec.read_only? and not spec.dangerous? do
          assert SecurityPolicy.classify_risk_level(spec) == :read_only,
                 "Tool #{name} is read-only but did not classify as :read_only"
        end
      end
    end

    test "dev environment authorizes read-only Foundation tools" do
      context = %{
        auth_token: "test",
        scopes: [
          "mcp:read",
          "mcp:exec",
          "mcp:observe",
          "mcp:search",
          "mcp:memory",
          "mcp:verify",
          "mcp:operate",
          "mcp:reason"
        ],
        environment: :dev,
        caller_ip: nil,
        session_id: nil
      }

      specs = Foundation.all_tool_specs()

      authorized =
        specs
        |> Map.values()
        |> Enum.filter(fn spec -> spec.read_only? and not spec.dangerous? end)
        |> Enum.map(fn spec -> {spec.name, SecurityPolicy.authorize_tool(spec, context)} end)

      denials = Enum.filter(authorized, fn {_, result} -> result != :allowed end)

      assert denials == [],
             "Read-only tools should be allowed in dev environment, got denials: #{inspect(denials)}"
    end
  end

  describe "input-schema validity for every tool" do
    test "every tool has a well-formed JSON Schema object" do
      specs = Foundation.all_tool_specs()

      for {name, spec} <- specs do
        schema = spec.input_schema
        assert is_map(schema), "Tool #{name} has non-map input_schema"
        assert schema["type"] == "object", "Tool #{name} input_schema.type != object"

        assert is_map(schema["properties"] || %{}),
               "Tool #{name} input_schema.properties is not a map"
      end
    end

    test "every input_schema property declares a type, $ref, or an explicit any-type description" do
      specs = Foundation.all_tool_specs()

      for {name, spec} <- specs do
        for {prop_name, prop_schema} <- Map.get(spec.input_schema, "properties", %{}) do
          has_type = Map.has_key?(prop_schema, "type")
          has_ref = Map.has_key?(prop_schema, "$ref")
          # JSON Schema allows untyped properties (any-type). Require an
          # explicit description as documentation in that case.
          has_description = Map.has_key?(prop_schema, "description")

          assert has_type or has_ref or has_description,
                 "Tool #{name}.#{prop_name} has neither type, $ref, nor description"
        end
      end
    end
  end

  describe "MCP protocol serialization" do
    test "every tool spec converts to a valid MCP tool definition" do
      specs = Foundation.all_tool_specs()

      for {name, spec} <- specs do
        mcp = ToolSpec.to_mcp_tool(spec)

        assert mcp["name"] == name
        assert is_binary(mcp["description"])
        assert is_map(mcp["inputSchema"])
      end
    end
  end

  # ---------------------------------------------------------------------------
  # Helpers
  # ---------------------------------------------------------------------------

  defp spec_to_registry_tool(%ToolSpec{} = spec) do
    %{
      name: spec.name,
      description: spec.summary,
      inputSchema: spec.input_schema,
      handler: spec.handler,
      category: spec.category,
      taxonomy_category: spec.taxonomy_category,
      read_only?: spec.read_only?,
      auth_scope: spec.auth_scope
    }
  end
end
