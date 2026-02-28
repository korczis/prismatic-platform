defmodule Mix.Tasks.Helpers.ProductIsolationHelperTest do
  @moduledoc """
  Tests for ProductIsolationHelper endpoint configuration.

  Verifies correct port assignment, endpoint enable/disable logic,
  and config merge (not overwrite) behavior.

  REGRESSION TRAPS: Tests that Application.put_env sets COMPLETE config
  (not just server: true/false which overwrites everything).
  """

  use ExUnit.Case, async: false

  @moduletag :product_isolation

  # Load the helper module
  Code.require_file("lib/mix/tasks/helpers/product_isolation_helper.ex")

  alias Mix.Tasks.Helpers.ProductIsolationHelper

  describe "setup_product_environment/2" do
    setup do
      # Save original env vars
      original_product = System.get_env("PRISMATIC_PRODUCT")
      original_port = System.get_env("PORT")
      original_mcp = System.get_env("PRISMATIC_MCP_DISABLED")
      original_mix_env = System.get_env("MIX_ENV")

      on_exit(fn ->
        # Restore env vars
        if original_product, do: System.put_env("PRISMATIC_PRODUCT", original_product),
          else: System.delete_env("PRISMATIC_PRODUCT")
        if original_port, do: System.put_env("PORT", original_port),
          else: System.delete_env("PORT")
        if original_mcp, do: System.put_env("PRISMATIC_MCP_DISABLED", original_mcp),
          else: System.delete_env("PRISMATIC_MCP_DISABLED")
        if original_mix_env, do: System.put_env("MIX_ENV", original_mix_env),
          else: System.delete_env("MIX_ENV")
      end)

      :ok
    end

    test "sets PRISMATIC_PRODUCT environment variable" do
      ProductIsolationHelper.setup_product_environment(:perimeter, 4001)
      assert System.get_env("PRISMATIC_PRODUCT") == "perimeter"
    end

    test "sets PORT environment variable" do
      ProductIsolationHelper.setup_product_environment(:perimeter, 4001)
      assert System.get_env("PORT") == "4001"
    end

    test "sets MIX_ENV to dev" do
      ProductIsolationHelper.setup_product_environment(:perimeter, 4001)
      assert System.get_env("MIX_ENV") == "dev"
    end

    test "disables MCP" do
      ProductIsolationHelper.setup_product_environment(:perimeter, 4001)
      assert System.get_env("PRISMATIC_MCP_DISABLED") == "1"
    end
  end

  describe "configure_endpoints_for_product/1 - Port Assignment" do
    setup do
      # Save original PORT
      original_port = System.get_env("PORT")
      on_exit(fn ->
        if original_port, do: System.put_env("PORT", original_port),
          else: System.delete_env("PORT")
      end)
      System.delete_env("PORT")
      :ok
    end

    test "perimeter gets default port 4001" do
      ProductIsolationHelper.configure_endpoints_for_product(:perimeter)

      config = Application.get_env(:prismatic_perimeter_web, PrismaticPerimeterWeb.Endpoint)
      assert config[:http] == [ip: {127, 0, 0, 1}, port: 4001]
    end

    test "ai_drift gets default port 4002" do
      ProductIsolationHelper.configure_endpoints_for_product(:ai_drift)

      config = Application.get_env(:ai_drift_web, AiDriftWeb.Endpoint)
      assert config[:http] == [ip: {127, 0, 0, 1}, port: 4002]
    end

    test "sparkline gets default port 4003" do
      ProductIsolationHelper.configure_endpoints_for_product(:sparkline)

      config = Application.get_env(:sparkline, SparklineWeb.Endpoint)
      assert config[:http] == [ip: {127, 0, 0, 1}, port: 4003]
    end

    test "PORT env var overrides default port" do
      System.put_env("PORT", "5555")
      ProductIsolationHelper.configure_endpoints_for_product(:perimeter)

      config = Application.get_env(:prismatic_perimeter_web, PrismaticPerimeterWeb.Endpoint)
      assert config[:http] == [ip: {127, 0, 0, 1}, port: 5555]
    end
  end

  describe "configure_endpoints_for_product/1 - Endpoint Enable/Disable" do
    setup do
      original_port = System.get_env("PORT")
      on_exit(fn ->
        if original_port, do: System.put_env("PORT", original_port),
          else: System.delete_env("PORT")
      end)
      System.delete_env("PORT")
      :ok
    end

    test "perimeter mode enables only perimeter endpoint" do
      ProductIsolationHelper.configure_endpoints_for_product(:perimeter)

      perimeter_config = Application.get_env(:prismatic_perimeter_web, PrismaticPerimeterWeb.Endpoint)
      assert perimeter_config[:server] == true

      sparkline_config = Application.get_env(:sparkline, SparklineWeb.Endpoint, [])
      assert sparkline_config[:server] == false

      ai_drift_config = Application.get_env(:ai_drift_web, AiDriftWeb.Endpoint, [])
      assert ai_drift_config[:server] == false
    end

    test "ai_drift mode enables only ai_drift endpoint" do
      ProductIsolationHelper.configure_endpoints_for_product(:ai_drift)

      ai_drift_config = Application.get_env(:ai_drift_web, AiDriftWeb.Endpoint)
      assert ai_drift_config[:server] == true

      perimeter_config = Application.get_env(:prismatic_perimeter_web, PrismaticPerimeterWeb.Endpoint, [])
      assert perimeter_config[:server] == false
    end

    test "sparkline mode enables only sparkline endpoint" do
      ProductIsolationHelper.configure_endpoints_for_product(:sparkline)

      sparkline_config = Application.get_env(:sparkline, SparklineWeb.Endpoint)
      assert sparkline_config[:server] == true

      perimeter_config = Application.get_env(:prismatic_perimeter_web, PrismaticPerimeterWeb.Endpoint, [])
      assert perimeter_config[:server] == false
    end
  end

  describe "REGRESSION TRAP - Complete Config (not overwrite)" do
    setup do
      original_port = System.get_env("PORT")
      on_exit(fn ->
        if original_port, do: System.put_env("PORT", original_port),
          else: System.delete_env("PORT")
      end)
      System.delete_env("PORT")
      :ok
    end

    test "enabled endpoint gets FULL config with http, port, and server" do
      ProductIsolationHelper.configure_endpoints_for_product(:perimeter)

      config = Application.get_env(:prismatic_perimeter_web, PrismaticPerimeterWeb.Endpoint)

      # REGRESSION TRAP: Config MUST include all these keys
      assert Keyword.has_key?(config, :http),
             "REGRESSION: :http key missing from endpoint config!"
      assert Keyword.has_key?(config, :server),
             "REGRESSION: :server key missing from endpoint config!"
      assert Keyword.has_key?(config, :secret_key_base),
             "REGRESSION: :secret_key_base missing from endpoint config!"

      # Verify port is in http config
      [ip: {127, 0, 0, 1}, port: port] = config[:http]
      assert port == 4001, "Port should be 4001 for perimeter, got #{port}"
    end

    test "disabled endpoint preserves existing config" do
      # Set up initial config for sparkline
      Application.put_env(:sparkline, SparklineWeb.Endpoint,
        http: [ip: {127, 0, 0, 1}, port: 4003],
        secret_key_base: "original_secret",
        custom_key: "should_be_preserved"
      )

      # Run perimeter mode (sparkline should be disabled but config preserved)
      ProductIsolationHelper.configure_endpoints_for_product(:perimeter)

      config = Application.get_env(:sparkline, SparklineWeb.Endpoint, [])

      # Server MUST be false
      assert config[:server] == false

      # Original config SHOULD be preserved (merged, not overwritten)
      assert config[:custom_key] == "should_be_preserved",
             "REGRESSION: Existing config was overwritten instead of merged!"
    end

    test "source code does NOT use simple Application.put_env with only server key" do
      # Use project root path (handles both app-level and root-level test execution)
      source_path =
        [File.cwd!(), "lib/mix/tasks/helpers/product_isolation_helper.ex"]
        |> Path.join()
        |> then(fn path ->
          if File.exists?(path), do: path,
          else: Path.join([File.cwd!(), "..", "..", "lib/mix/tasks/helpers/product_isolation_helper.ex"])
        end)
      {:ok, source} = File.read(source_path)

      # REGRESSION TRAP: Must NOT contain the old pattern that overwrites config
      refute String.contains?(source, "Application.put_env(app, endpoint, server:"),
             "REGRESSION: Found old pattern 'Application.put_env(app, endpoint, server:)' " <>
               "which overwrites entire config!"

      # MUST contain http config for enabled endpoints
      assert String.contains?(source, "http: [ip:") or String.contains?(source, ":http"),
             "Endpoint config must include :http with port binding"
    end
  end

  describe "check_for_misuse/0" do
    setup do
      original_product = System.get_env("PRISMATIC_PRODUCT")
      original_task = System.get_env("_PRODUCT_TASK_RUNNING")

      on_exit(fn ->
        if original_product, do: System.put_env("PRISMATIC_PRODUCT", original_product),
          else: System.delete_env("PRISMATIC_PRODUCT")
        if original_task, do: System.put_env("_PRODUCT_TASK_RUNNING", original_task),
          else: System.delete_env("_PRODUCT_TASK_RUNNING")
      end)

      :ok
    end

    test "does not warn when PRISMATIC_PRODUCT not set" do
      System.delete_env("PRISMATIC_PRODUCT")
      System.delete_env("_PRODUCT_TASK_RUNNING")

      # Should not raise or print warning
      ProductIsolationHelper.check_for_misuse()
    end

    test "does not warn when _PRODUCT_TASK_RUNNING is set" do
      System.put_env("PRISMATIC_PRODUCT", "perimeter")
      System.put_env("_PRODUCT_TASK_RUNNING", "true")

      # Should not print warning
      ProductIsolationHelper.check_for_misuse()
    end
  end
end
