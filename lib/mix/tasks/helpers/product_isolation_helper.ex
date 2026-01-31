defmodule Mix.Tasks.Helpers.ProductIsolationHelper do
  @moduledoc """
  Helper functions for Product Isolation Framework mix tasks.
  """

  @doc """
  Configures environment for product isolation.
  """
  def setup_product_environment(product, port) do
    IO.puts("[info] Setting up #{product}-only development environment...")

    # Set product isolation mode
    System.put_env("PRISMATIC_PRODUCT", to_string(product))
    IO.puts("[info] PRISMATIC_PRODUCT=#{product} (product isolation enabled)")

    # Set product port
    System.put_env("PORT", to_string(port))

    # Ensure development environment
    System.put_env("MIX_ENV", "dev")

    # Disable MCP in product mode (it's not needed)
    System.put_env("PRISMATIC_MCP_DISABLED", "1")

    # Configure endpoints based on product
    configure_endpoints_for_product(product)
  end

  @doc """
  Configures endpoint server settings based on active product.
  """
  def configure_endpoints_for_product(product) do
    # Get port from env or use defaults
    port =
      case product do
        :perimeter -> String.to_integer(System.get_env("PORT") || "4001")
        :ai_drift -> String.to_integer(System.get_env("PORT") || "4002")
        :sparkline -> String.to_integer(System.get_env("PORT") || "4003")
        _ -> 4000
      end

    # Disable all endpoints by default
    endpoints = [
      {:sparkline, SparklineWeb.Endpoint},
      {:prismatic_web, PrismaticWeb.Endpoint},
      {:prismatic_hawkeye_web, PrismaticHawkeyeWeb.Endpoint},
      {:prismatic_perimeter_web, PrismaticPerimeterWeb.Endpoint},
      {:ai_drift_web, AiDriftWeb.Endpoint}
    ]

    for {app, endpoint} <- endpoints do
      # Only enable the endpoint for the active product
      server_enabled = should_endpoint_start?(app, product)

      if server_enabled do
        # For enabled endpoint, set full config including port
        Application.put_env(app, endpoint,
          http: [ip: {127, 0, 0, 1}, port: port],
          server: true,
          secret_key_base: "dev_secret_key_base_#{app}",
          debug_errors: true,
          code_reloader: true
        )
        IO.puts("[info] Enabling #{app} endpoint on port #{port}")
      else
        # Disable server for other endpoints
        existing_config = Application.get_env(app, endpoint, [])
        updated_config = Keyword.put(existing_config, :server, false)
        Application.put_env(app, endpoint, updated_config)
      end
    end
  end

  defp should_endpoint_start?(:prismatic_perimeter_web, :perimeter), do: true
  defp should_endpoint_start?(:ai_drift_web, :ai_drift), do: true
  defp should_endpoint_start?(:sparkline, :sparkline), do: true
  defp should_endpoint_start?(_, _), do: false

  @doc """
  Warns if mix phx.server is used with PRISMATIC_PRODUCT set.
  """
  def check_for_misuse do
    if System.get_env("PRISMATIC_PRODUCT") && System.get_env("_PRODUCT_TASK_RUNNING") != "true" do
      IO.puts("""

      ⚠️  WARNING: PRISMATIC_PRODUCT is set but you're using mix phx.server directly.

      For proper product isolation, use:
        mix #{System.get_env("PRISMATIC_PRODUCT")}.server

      Current configuration may not provide complete isolation.
      """)
    end
  end
end