defmodule SparklineWeb.Api.V1.DodoTestController do
  @moduledoc """
  Temporary test controller to verify Dodo configuration
  This should be removed after confirming the fix works
  """
  use SparklineWeb, :controller
  require Logger

  def test_config(conn, _params) do
    # Get the Dodo configuration
    config = Application.get_env(:sparkline, :dodo, [])

    # Get the environment value
    environment = config[:environment] || :test

    # Determine checkout base URL based on environment
    checkout_base =
      case environment do
        :production -> "https://checkout.dodopayments.com"
        :sandbox -> "https://sandbox.checkout.dodopayments.com"
        :test -> "https://test.checkout.dodopayments.com"
        _ -> "https://test.checkout.dodopayments.com"
      end

    # Generate a test checkout URL
    session_id = "sess_test_#{:rand.uniform(1_000_000)}"
    product_id = "pdt_0NVgfw3xekACXtEBDfnWf"
    checkout_url = "#{checkout_base}/buy/#{product_id}?session=#{session_id}"

    # Log for debugging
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
        api_key_present: !is_nil(config[:api_key]),
        webhook_secret_present: !is_nil(config[:webhook_secret])
      }
    })
  end
end
