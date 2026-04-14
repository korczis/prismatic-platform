defmodule PrismaticOsintCore.ToolTest do
  use ExUnit.Case, async: true
  doctest PrismaticOsintCore.Tool

  alias PrismaticOsintCore.{Tool, ToolRegistry}

  setup do
    # Ensure clean ETS state for each test
    if :ets.info(:osint_tools) != :undefined, do: :ets.delete_all_objects(:osint_tools)
    :ok
  end

  defmodule MockSourceAdapter do
    use PrismaticOsintCore.Tool

    register_tool(%{
      slug: "test-source",
      name: "Test Source",
      description: "A test source adapter",
      category: :test,
      api_style: :search,
      requires_auth: false,
      input_fields: [
        %{name: :query, type: :text, label: "Search Query", required: true}
      ],
      tags: ["test", "mock"]
    })

    @impl true
    def search(query, _opts \\ []) do
      {:ok, %{query: query, results: ["test-result-1", "test-result-2"]}}
    end
  end

  defmodule MockProviderAdapter do
    use PrismaticOsintCore.Tool

    register_tool(%{
      slug: "test-provider",
      name: "Test Provider",
      description: "A test provider adapter",
      category: :test,
      api_style: :provider,
      requires_auth: true,
      auth_env_var: "TEST_API_KEY",
      input_fields: [
        %{name: :target, type: :ip, label: "Target IP", required: true},
        %{name: :depth, type: :integer, label: "Analysis Depth", required: false, default: 1}
      ],
      tags: ["test", "provider"]
    })

    @impl true
    def init(opts \\ []) do
      case System.get_env("TEST_API_KEY") do
        nil -> {:error, :missing_api_key}
        key -> {:ok, %{api_key: key, opts: opts}}
      end
    end

    @impl true
    def run(client, query, params \\ %{}) do
      depth = Map.get(params, "depth", 1)

      {:ok,
       %{client: client, query: query, depth: depth, provider_results: ["result-a", "result-b"]}}
    end
  end

  describe "__using__ macro" do
    test "injects Tool behaviour" do
      assert MockSourceAdapter.__info__(:attributes)[:behaviour] == [PrismaticOsintCore.Tool]
      assert MockProviderAdapter.__info__(:attributes)[:behaviour] == [PrismaticOsintCore.Tool]
    end

    test "imports register_tool/1" do
      # Test that register_tool is available by checking the compiled config
      assert function_exported?(MockSourceAdapter, :get_tool_config, 0)
      assert function_exported?(MockProviderAdapter, :get_tool_config, 0)
    end
  end

  describe "register_tool/1 macro" do
    test "stores tool configuration via get_tool_config/0" do
      config = MockSourceAdapter.get_tool_config()
      assert config.slug == "test-source"
      assert config.name == "Test Source"
      assert config.api_style == :search
      assert config.requires_auth == false
      assert length(config.input_fields) == 1
      assert config.tags == ["test", "mock"]
    end

    test "validates required configuration fields" do
      assert_raise ArgumentError, ~r/Tool configuration must include :slug/, fn ->
        defmodule BadAdapter do
          use PrismaticOsintCore.Tool
          register_tool(%{name: "Missing Slug"})
        end
      end
    end

    test "validates slug format" do
      assert_raise ArgumentError, ~r/Tool slug must be a string/, fn ->
        defmodule BadSlugAdapter do
          use PrismaticOsintCore.Tool
          register_tool(%{slug: :invalid_slug, name: "Bad Slug"})
        end
      end
    end

    test "validates api_style enum" do
      assert_raise ArgumentError, ~r/Tool api_style must be :search or :provider/, fn ->
        defmodule BadApiStyleAdapter do
          use PrismaticOsintCore.Tool
          register_tool(%{slug: "bad-style", name: "Bad Style", api_style: :invalid})
        end
      end
    end
  end

  describe "execute_tool/2 callback" do
    test "MockSourceAdapter provides search implementation" do
      assert function_exported?(MockSourceAdapter, :search, 2)
      {:ok, result} = MockSourceAdapter.search("test query")
      assert result.query == "test query"
      assert result.results == ["test-result-1", "test-result-2"]
    end

    test "MockProviderAdapter provides init and run implementations" do
      assert function_exported?(MockProviderAdapter, :init, 1)
      assert function_exported?(MockProviderAdapter, :run, 3)

      # Test without API key
      assert MockProviderAdapter.init() == {:error, :missing_api_key}

      # Test with API key
      System.put_env("TEST_API_KEY", "***REMOVED***")
      {:ok, client} = MockProviderAdapter.init(timeout: 5000)
      assert client.api_key == "***REMOVED***"

      {:ok, result} = MockProviderAdapter.run(client, "192.168.1.1", %{"depth" => 3})
      assert result.client == client
      assert result.query == "192.168.1.1"
      assert result.depth == 3

      System.delete_env("TEST_API_KEY")
    end
  end

  describe "default_execute/3" do
    test "routes to search/2 for :search api_style" do
      query = "test search"
      params = %{"limit" => 10}
      opts = [timeout: 1000]

      result = Tool.default_execute(MockSourceAdapter, query, params, opts)
      assert {:ok, data} = result
      assert data.query == query
      assert data.results == ["test-result-1", "test-result-2"]
    end

    test "routes to init/1 + run/2 for :provider api_style" do
      System.put_env("TEST_API_KEY", "test-provider-key")

      query = "8.8.8.8"
      params = %{"depth" => 2}
      opts = [timeout: 2000]

      result = Tool.default_execute(MockProviderAdapter, query, params, opts)
      assert {:ok, data} = result
      assert data.query == query
      assert data.depth == 2
      assert data.provider_results == ["result-a", "result-b"]

      System.delete_env("TEST_API_KEY")
    end

    test "handles init/1 errors gracefully for :provider api_style" do
      # Ensure no API key is set
      System.delete_env("TEST_API_KEY")

      result = Tool.default_execute(MockProviderAdapter, "target", %{}, [])
      assert result == {:error, :missing_api_key}
    end

    test "returns error for unknown api_style" do
      defmodule BadStyleConfig do
        @moduledoc false
        def get_tool_config, do: %{api_style: :unknown}
      end

      assert {:error, {:unknown_api_style, :unknown, BadStyleConfig}} =
               Tool.default_execute(BadStyleConfig, "query", %{}, [])
    end

    test "emits :telemetry start/stop span around adapter execution (OTEL pillar)" do
      handler_id = "tool-telemetry-test-#{System.unique_integer([:positive])}"
      parent = self()

      :telemetry.attach_many(
        handler_id,
        [
          [:prismatic_osint, :tool, :execute, :start],
          [:prismatic_osint, :tool, :execute, :stop]
        ],
        fn event, measurements, metadata, _ ->
          send(parent, {:telemetry, event, measurements, metadata})
        end,
        nil
      )

      try do
        assert {:ok, _} = Tool.default_execute(MockSourceAdapter, "telemetry", %{}, [])

        assert_receive {:telemetry, [:prismatic_osint, :tool, :execute, :start], _m1, meta_start},
                       500

        assert meta_start.slug == "test-source"
        assert meta_start.api_style == :search
        assert meta_start.module == MockSourceAdapter

        assert_receive {:telemetry, [:prismatic_osint, :tool, :execute, :stop], measurements,
                        meta_stop},
                       500

        assert is_integer(measurements.duration) and measurements.duration >= 0
        assert meta_stop.status == :ok
      after
        :telemetry.detach(handler_id)
      end
    end

    test "telemetry stop metadata reflects :error status on adapter error" do
      System.delete_env("TEST_API_KEY")
      handler_id = "tool-telemetry-err-#{System.unique_integer([:positive])}"
      parent = self()

      :telemetry.attach(
        handler_id,
        [:prismatic_osint, :tool, :execute, :stop],
        fn _event, _measurements, metadata, _ ->
          send(parent, {:telemetry_stop, metadata})
        end,
        nil
      )

      try do
        assert {:error, :missing_api_key} =
                 Tool.default_execute(MockProviderAdapter, "x", %{}, [])

        assert_receive {:telemetry_stop, %{status: :error, slug: "test-provider"}}, 500
      after
        :telemetry.detach(handler_id)
      end
    end
  end

  describe "__after_compile__ integration" do
    test "registers tools with ToolRegistry" do
      # Start ToolRegistry if not already running
      unless GenServer.whereis(ToolRegistry) do
        {:ok, _} = ToolRegistry.start_link([])
      end

      # Clean ETS tables to start fresh
      :ets.delete_all_objects(:osint_tools)
      :ets.delete_all_objects(:osint_search)
      :ets.delete_all_objects(:osint_categories)

      # Manually register tools (compile-time @after_compile may not have
      # had ToolRegistry running, so re-register now)
      source_config = MockSourceAdapter.get_tool_config()
      provider_config = MockProviderAdapter.get_tool_config()

      :ok = ToolRegistry.register_tool(MockSourceAdapter, source_config)
      :ok = ToolRegistry.register_tool(MockProviderAdapter, provider_config)

      {:ok, tools} = ToolRegistry.list_tools()

      source_tool = Enum.find(tools, fn {_mod, config} -> config.slug == "test-source" end)
      provider_tool = Enum.find(tools, fn {_mod, config} -> config.slug == "test-provider" end)

      assert source_tool != nil
      assert provider_tool != nil

      {mod, config} = source_tool
      assert mod == MockSourceAdapter
      assert config.name == "Test Source"
      assert config.api_style == :search

      {mod, config} = provider_tool
      assert mod == MockProviderAdapter
      assert config.name == "Test Provider"
      assert config.api_style == :provider
    end
  end

  describe "input field validation" do
    test "validates input_fields structure" do
      assert_raise ArgumentError, ~r/input_fields must be a list/, fn ->
        defmodule BadInputFieldsAdapter do
          use PrismaticOsintCore.Tool

          register_tool(%{
            slug: "bad-inputs",
            name: "Bad Inputs",
            input_fields: "not a list"
          })
        end
      end
    end

    test "validates input field maps" do
      assert_raise ArgumentError, ~r/Each input field must have :name, :type, :label/, fn ->
        defmodule BadFieldAdapter do
          use PrismaticOsintCore.Tool

          register_tool(%{
            slug: "bad-field",
            name: "Bad Field",
            # Missing type and label
            input_fields: [%{name: :query}]
          })
        end
      end
    end
  end

  describe "authentication configuration" do
    test "requires_auth true requires auth_env_var" do
      assert_raise ArgumentError,
                   ~r/Tools with requires_auth: true must specify auth_env_var/,
                   fn ->
                     defmodule NoEnvVarAdapter do
                       use PrismaticOsintCore.Tool

                       register_tool(%{
                         slug: "no-env-var",
                         name: "No Env Var",
                         requires_auth: true
                       })
                     end
                   end
    end

    test "requires_auth false allows missing auth_env_var" do
      # Should not raise
      defmodule NoAuthAdapter do
        use PrismaticOsintCore.Tool

        register_tool(%{
          slug: "no-auth",
          name: "No Auth Required",
          requires_auth: false
        })
      end

      config = NoAuthAdapter.get_tool_config()
      assert config.requires_auth == false
      assert Map.get(config, :auth_env_var) == nil
    end
  end

  describe "category validation" do
    test "allows valid categories" do
      valid_categories = [:czech, :global, :eu, :uk, :us, :sanctions, :universal, :test]

      for category <- valid_categories do
        defmodule Module.concat([TestCategoryAdapter, String.capitalize(to_string(category))]) do
          use PrismaticOsintCore.Tool

          register_tool(%{
            slug: "test-#{category}",
            name: "Test #{category}",
            category: category
          })
        end
      end
    end

    test "validates category enum" do
      assert_raise ArgumentError, ~r/Tool category must be one of/, fn ->
        defmodule BadCategoryAdapter do
          use PrismaticOsintCore.Tool

          register_tool(%{
            slug: "bad-category",
            name: "Bad Category",
            category: :invalid_category
          })
        end
      end
    end
  end
end
