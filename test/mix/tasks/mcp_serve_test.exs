defmodule Mix.Tasks.Mcp.ServeTest do
  use ExUnit.Case
  import ExUnit.CaptureIO

  alias Mix.Tasks.Mcp.Serve

  describe "argument parsing" do
    test "parses categories correctly" do
      assert Serve.parse_categories("all") == [:observe, :search, :memory, :act, :verify, :operate, :reason]
      assert Serve.parse_categories("observe,search") == [:observe, :search]
      assert Serve.parse_categories("observe,invalid,search") == [:observe, :search]
    end

    test "parses security levels" do
      assert Serve.parse_security_level("minimal") == :minimal
      assert Serve.parse_security_level("basic") == :basic
      assert Serve.parse_security_level("strict") == :strict
      assert Serve.parse_security_level("paranoid") == :paranoid
      assert Serve.parse_security_level("invalid") == :basic
    end

    test "parses feature flags" do
      flags = Serve.parse_feature_flags("stdio,telemetry,audit")
      assert :stdio in flags
      assert :telemetry in flags
      assert :audit in flags
      refute :websocket in flags
    end
  end

  describe "help display" do
    test "shows comprehensive help" do
      output = capture_io(fn ->
        Serve.show_help()
      end)

      assert output =~ "MCP Serve - Enhanced Model Context Protocol Server"
      assert output =~ "--categories"
      assert output =~ "--security-level"
      assert output =~ "observe (5)"
      assert output =~ "minimal     - Basic validation only"
    end
  end

  describe "server configuration" do
    test "builds server config from options" do
      opts = [
        categories: "observe,search",
        security_level: "strict",
        timeout: 45000,
        log_level: "info"
      ]

      config = Serve.build_server_config(opts)

      assert config.categories == [:observe, :search]
      assert config.security_level == :strict
      assert config.timeout_ms == 45000
      assert config.log_level == :info
    end

    test "uses environment variable fallbacks" do
      System.put_env("MCP_CATEGORIES", "memory,act")
      System.put_env("MCP_SECURITY_LEVEL", "paranoid")

      config = Serve.build_server_config([])

      assert config.categories == [:memory, :act]
      assert config.security_level == :paranoid

      # Cleanup
      System.delete_env("MCP_CATEGORIES")
      System.delete_env("MCP_SECURITY_LEVEL")
    end
  end

  describe "tool registry" do
    test "registers foundation tools" do
      count = Serve.register_foundation_tools()
      assert count == 17
    end

    test "validates tool specs" do
      # Test with valid tool spec
      valid_spec = %{
        name: "test.tool",
        description: "Test tool",
        taxonomy_category: :observe
      }
      assert Serve.validate_tool_spec(valid_spec) == :ok

      # Test with invalid tool spec
      invalid_spec = %{
        description: "Missing name"
      }
      assert {:error, _} = Serve.validate_tool_spec(invalid_spec)
    end
  end

  describe "security configuration" do
    test "adjusts tools for security levels" do
      spec = %{
        name: "test.tool",
        timeout_ms: 120_000,
        read_only?: false,
        dangerous?: false
      }

      minimal_spec = Serve.adjust_tool_for_security(spec, :minimal)
      assert minimal_spec == spec

      paranoid_spec = Serve.adjust_tool_for_security(spec, :paranoid)
      assert paranoid_spec.timeout_ms == 15_000
      assert paranoid_spec.auth_scope == "mcp:admin"
      assert paranoid_spec.dangerous? == true
    end

    test "configures rate limiting by security level" do
      rate_limit = fn level ->
        config = %{security_level: level}
        Serve.configure_application(config)
        Application.get_env(:prismatic_mcp, :rate_limit)
      end

      minimal_limit = rate_limit.(:minimal)
      assert minimal_limit.max == 1000

      paranoid_limit = rate_limit.(:paranoid)
      assert paranoid_limit.max == 60
    end
  end

  describe "category registration" do
    test "registers observe tools correctly" do
      count = Serve.register_observe_tools(:basic)
      assert count == 5
    end

    test "filters act tools in strict mode" do
      basic_count = Serve.register_act_tools(:basic)
      strict_count = Serve.register_act_tools(:strict)
      paranoid_count = Serve.register_act_tools(:paranoid)

      assert basic_count > strict_count
      assert strict_count > paranoid_count
      assert paranoid_count == 0
    end

    test "disables dangerous tools in paranoid mode" do
      count = Serve.register_operate_tools(:paranoid)
      assert count == 0
    end
  end
end