defmodule SparklineWeb.Api.V1.DodoTestController do
  @moduledoc """
  Temporary test controller to verify Dodo configuration.

  **SECURITY**: This controller is protected by compile-time guards.
  In production builds, all functions return 404 Not Found.

  This should be removed after confirming the fix works.
  """
  use SparklineWeb, :controller

  # SECURITY: Compile-time guard - only compile actual implementations in dev/test environments
  if Application.compile_env(:sparkline, :dev_routes) do
    require Logger

    def test_config(conn, _params) do
      config = Application.get_env(:sparkline, :dodo, [])
      environment = Map.get(config, :environment, :test)

      checkout_base =
        case environment do
          :production -> "https://checkout.dodopayments.com"
          :sandbox -> "https://sandbox.checkout.dodopayments.com"
          :test -> "https://test.checkout.dodopayments.com"
          _ -> "https://test.checkout.dodopayments.com"
        end

      session_id = "sess_test_#{:rand.uniform(1_000_000)}"
      product_id = "pdt_0NVgfw3xekACXtEBDfnWf"
      checkout_url = "#{checkout_base}/buy/#{product_id}?session=#{session_id}"

      Logger.warning("Dodo test endpoint accessed",
        environment: environment,
        dodo_env_var: System.get_env("DODO_ENVIRONMENT"),
        mix_env: System.get_env("MIX_ENV"),
        checkout_base: checkout_base
      )

      json(conn, %{
        environment: environment,
        dodo_env_var: System.get_env("DODO_ENVIRONMENT"),
        mix_env: System.get_env("MIX_ENV"),
        checkout_base: checkout_base,
        sample_checkout_url: checkout_url,
        config: %{
          api_key_present: !is_nil(Map.get(config, :api_key)),
          webhook_secret_present: !is_nil(Map.get(config, :webhook_secret))
        }
      })
    end
  else
    # Production build - endpoint returns 404
    require Logger

    def test_config(conn, _params) do
      Logger.warning("[SECURITY] Production access attempt to DodoTestController",
        path: conn.request_path,
        remote_ip: to_string(:inet.ntoa(conn.remote_ip))
      )

      conn
      |> put_status(:not_found)
      |> json(%{error: %{code: "not_found", message: "Endpoint not available"}})
      |> halt()
    end
  end
end
