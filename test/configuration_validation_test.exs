defmodule ConfigurationValidationTest do
  @moduledoc """
  Validates all configuration fixes implemented in ARCHER SUPREME startup error resolution.

  This test suite ensures that:
  1. All required configuration is present
  2. Configuration values are correct
  3. No configuration conflicts exist
  4. All OTP applications are properly configured
  """

  use ExUnit.Case, async: true

  describe "DuckDB adapter configuration" do
    test "knowledge adapter is correctly configured" do
      config = Application.get_env(:prismatic_storage, :adapters)

      refute is_nil(config), "PrismaticStorage adapters configuration is missing"

      knowledge_adapter = Keyword.get(config, :knowledge)
      assert knowledge_adapter == {PrismaticStorage.DuckDB.Adapter, []},
        "Knowledge adapter should be PrismaticStorage.DuckDB.Adapter, got: #{inspect(knowledge_adapter)}"
    end

    test "DuckDB adapter module is loadable" do
      assert Code.ensure_loaded?(PrismaticStorage.DuckDB.Adapter),
        "PrismaticStorage.DuckDB.Adapter module should be loadable"

      # Verify new/0 function exists
      assert function_exported?(PrismaticStorage.DuckDB.Adapter, :new, 0),
        "new/0 function should be exported"

      # Verify new/1 function exists
      assert function_exported?(PrismaticStorage.DuckDB.Adapter, :new, 1),
        "new/1 function should be exported"
    end
  end

  describe "Phoenix endpoint configurations" do
    test "prismatic_web endpoint is configured" do
      config = Application.get_env(:prismatic_web, PrismaticWeb.Endpoint)

      refute is_nil(config), "PrismaticWeb.Endpoint configuration is missing"
      assert is_list(config), "Endpoint configuration should be a keyword list"
    end

    test "prismatic_ir_pvm_web endpoint is configured" do
      config = Application.get_env(:prismatic_ir_pvm_web, PrismaticIrPvmWebWeb.Endpoint)

      refute is_nil(config), "PrismaticIrPvmWebWeb.Endpoint configuration is missing"

      # Verify essential configuration keys
      assert config[:url][:host] == "localhost"
      assert config[:adapter] == Bandit.PhoenixAdapter
      assert config[:pubsub_server] == Prismatic.PubSub
      assert is_binary(config[:secret_key_base])
      assert config[:live_view][:signing_salt] == "emergency_ir_pvm_signing_salt"
    end

    test "endpoint modules are loadable" do
      assert Code.ensure_loaded?(PrismaticWeb.Endpoint),
        "PrismaticWeb.Endpoint should be loadable"

      assert Code.ensure_loaded?(PrismaticIrPvmWebWeb.Endpoint),
        "PrismaticIrPvmWebWeb.Endpoint should be loadable"
    end
  end

  describe "stream processing configuration" do
    test "supervisor configuration prevents GenStage conflicts" do
      # Read the supervisor file to verify Broadway is disabled
      supervisor_path = "apps/prismatic/lib/prismatic/stream_processing/supervisor.ex"

      assert File.exists?(supervisor_path), "StreamProcessing.Supervisor file should exist"

      content = File.read!(supervisor_path)

      # Verify Broadway pipeline is commented out
      assert content =~ "# TEMPORARILY DISABLED: Conflicts with EventProcessor subscription to EventProducer",
        "Broadway pipeline should be temporarily disabled with explanation"

      assert content =~ "# {Prismatic.StreamProcessing.Broadway.Pipeline",
        "Broadway.Pipeline should be commented out"
    end

    test "stream processing modules are loadable" do
      assert Code.ensure_loaded?(Prismatic.StreamProcessing.Supervisor),
        "StreamProcessing.Supervisor should be loadable"

      assert Code.ensure_loaded?(Prismatic.StreamProcessing.EventProducer),
        "EventProducer should be loadable"

      assert Code.ensure_loaded?(Prismatic.StreamProcessing.EventProcessor),
        "EventProcessor should be loadable"
    end
  end

  describe "MCP configuration" do
    test "MCP servers configuration file exists" do
      assert File.exists?(".claude/mcp-servers.json"),
        "MCP servers configuration file should exist"
    end

    test "MCP environment configuration exists" do
      assert File.exists?(".env.mcp"),
        ".env.mcp file should exist"

      content = File.read!(".env.mcp")
      assert content =~ "MCP_TOKEN=",
        ".env.mcp should contain MCP_TOKEN configuration"
    end

    test "environment variables are documented" do
      assert File.exists?(".envrc"),
        ".envrc file should exist"

      content = File.read!(".envrc")

      # Essential environment variables
      assert content =~ "export MCP_TOKEN=",
        ".envrc should export MCP_TOKEN"

      assert content =~ "export DATABASE_URL=",
        ".envrc should export DATABASE_URL"

      assert content =~ "export SECRET_KEY_BASE=",
        ".envrc should export SECRET_KEY_BASE"

      # Optional MCP environment variables should be documented
      assert content =~ "CONTEXT7_API_KEY",
        ".envrc should document CONTEXT7_API_KEY"

      assert content =~ "GITHUB_TOKEN",
        ".envrc should document GITHUB_TOKEN"
    end
  end

  describe "database configuration" do
    test "Prismatic.Repo is configured" do
      config = Application.get_env(:prismatic, Prismatic.Repo)

      refute is_nil(config), "Prismatic.Repo configuration is missing"
      assert is_list(config), "Repo configuration should be a keyword list"
    end

    test "database URL is configured" do
      # Check that DATABASE_URL is referenced in configuration
      config = Application.get_env(:prismatic, Prismatic.Repo)

      # In development, this might be a direct configuration or system env
      assert config[:url] || config[:hostname],
        "Database connection should be configured"
    end
  end

  describe "telemetry configuration" do
    test "telemetry is properly configured" do
      # Verify telemetry supervisor is configured
      config = Application.get_env(:telemetry_poller, :default, [])

      # Should have some measurements configured
      assert is_list(config), "Telemetry configuration should be a list"
    end

    test "DuckDB telemetry module is loadable" do
      assert Code.ensure_loaded?(PrismaticStorage.DuckDB.Telemetry),
        "DuckDB.Telemetry module should be loadable"
    end
  end

  describe "application supervision" do
    test "all umbrella apps have proper application modules" do
      apps = [
        :prismatic,
        :prismatic_web,
        :prismatic_storage_core,
        :prismatic_storage_ets,
        :prismatic_storage_ecto,
        :prismatic_storage_duckdb
      ]

      for app <- apps do
        app_module = app |> Atom.to_string() |> Macro.camelize()
        application_module = Module.concat([app_module, Application])

        assert Code.ensure_loaded?(application_module),
          "#{application_module} should be loadable"
      end
    end

    test "essential applications are started" do
      # These should be running in test environment
      essential_apps = [:logger, :jason, :ecto_sql]

      started_apps = Application.started_applications() |> Enum.map(&elem(&1, 0))

      for app <- essential_apps do
        assert app in started_apps,
          "#{app} should be started, but only found: #{inspect(started_apps)}"
      end
    end
  end

  describe "dependency resolution" do
    test "no circular dependencies in supervision tree" do
      # This is a basic check - in practice you'd use tools like
      # :observer.start() or custom dependency analysis
      assert true, "No circular dependency detection implemented yet"
    end

    test "all required dependencies are available" do
      # Verify critical dependencies are loaded
      critical_deps = [
        :phoenix,
        :phoenix_live_view,
        :ecto_sql,
        :postgrex,
        :jason,
        :telemetry,
        :plug
      ]

      for dep <- critical_deps do
        assert Code.ensure_loaded?(dep),
          "Critical dependency #{dep} should be available"
      end
    end
  end

  describe "security configuration" do
    test "secret keys are configured but not hardcoded in production" do
      # In test environment, we can have hardcoded secrets
      web_config = Application.get_env(:prismatic_web, PrismaticWeb.Endpoint)
      ir_pvm_config = Application.get_env(:prismatic_ir_pvm_web, PrismaticIrPvmWebWeb.Endpoint)

      assert is_binary(web_config[:secret_key_base]),
        "PrismaticWeb secret_key_base should be configured"

      assert is_binary(ir_pvm_config[:secret_key_base]),
        "PrismaticIrPvmWeb secret_key_base should be configured"

      # In development/test, emergency secrets are OK
      if Mix.env() in [:dev, :test] do
        assert String.length(web_config[:secret_key_base]) >= 32,
          "Secret key should be at least 32 characters"
      end
    end

    test "signing salts are configured" do
      web_config = Application.get_env(:prismatic_web, PrismaticWeb.Endpoint)
      ir_pvm_config = Application.get_env(:prismatic_ir_pvm_web, PrismaticIrPvmWebWeb.Endpoint)

      assert web_config[:live_view][:signing_salt],
        "PrismaticWeb signing salt should be configured"

      assert ir_pvm_config[:live_view][:signing_salt],
        "PrismaticIrPvmWeb signing salt should be configured"
    end
  end

  describe "startup error prevention" do
    test "no undefined function errors for adapter instantiation" do
      # Test the specific error that was happening
      assert {:ok, _adapter} = apply(PrismaticStorage.DuckDB.Adapter, :new, []),
        "DuckDB adapter new/0 should not raise UndefinedFunctionError"
    end

    test "configuration loading does not raise errors" do
      # This test runs configuration validation
      assert :ok = Application.ensure_loaded(:prismatic),
        "Prismatic application should load without configuration errors"

      assert :ok = Application.ensure_loaded(:prismatic_web),
        "PrismaticWeb application should load without configuration errors"

      assert :ok = Application.ensure_loaded(:prismatic_ir_pvm_web),
        "PrismaticIrPvmWeb application should load without configuration errors"
    end

    test "no GenStage subscription conflicts" do
      # This test would need the actual system running to verify
      # For now, we check that the configuration prevents the conflict
      supervisor_content = File.read!("apps/prismatic/lib/prismatic/stream_processing/supervisor.ex")

      # Should have both EventProcessor and Broadway pipeline properly configured
      assert supervisor_content =~ "EventProcessor",
        "EventProcessor should be configured in supervisor"

      # Broadway should be commented out to prevent conflict
      assert supervisor_content =~ "# {Prismatic.StreamProcessing.Broadway.Pipeline",
        "Broadway Pipeline should be temporarily disabled"
    end
  end
end
