defmodule BanditAdapterConsistencyRegressionTest do
  @moduledoc """
  Regression test for Bandit adapter configuration consistency.

  This test prevents the configuration mismatch that caused:
  ** (EXIT) :badarg in Ranch acceptors supervisor

  Root cause: PrismaticApi.Endpoint was using default Phoenix.Endpoint
  (Cowboy/Ranch adapter) but configured with Bandit-specific options.

  Fix: Explicitly set adapter to Bandit.PhoenixAdapter in endpoint.
  """
  use ExUnit.Case

  describe "Bandit adapter consistency" do
    test "PrismaticApi.Endpoint uses Bandit adapter" do
      # Arrange: Get the endpoint's adapter configuration
      adapter = Application.get_env(:prismatic_api, PrismaticApi.Endpoint)[:adapter]

      # Act & Assert: Verify Bandit adapter is configured
      assert adapter == Bandit.PhoenixAdapter,
             "PrismaticApi.Endpoint must use Bandit.PhoenixAdapter, got: #{inspect(adapter)}"
    end

    test "PrismaticApi configuration is valid for Bandit" do
      # Arrange: Get the HTTP configuration
      http_config = Application.get_env(:prismatic_api, PrismaticApi.Endpoint)[:http] || []

      # Act: Check for problematic Cowboy-specific options
      cowboy_options = [:socket_options, :acceptor_pool_size, :max_connections]
      bandit_incompatible = Enum.any?(cowboy_options, &Keyword.has_key?(http_config, &1))

      # Assert: Configuration should not contain Cowboy-specific options
      refute bandit_incompatible,
             "HTTP config contains Cowboy-specific options incompatible with Bandit: #{inspect(http_config)}"
    end

    test "PrismaticWeb.Endpoint also uses Bandit for consistency" do
      # Arrange: Get PrismaticWeb endpoint adapter
      web_adapter = Application.get_env(:prismatic_web, PrismaticWeb.Endpoint)[:adapter]
      api_adapter = Application.get_env(:prismatic_api, PrismaticApi.Endpoint)[:adapter]

      # Act & Assert: Both endpoints should use same adapter for consistency
      assert web_adapter == api_adapter,
             "Both endpoints should use same adapter. Web: #{inspect(web_adapter)}, API: #{inspect(api_adapter)}"
    end

    test "Bandit configuration is structurally valid" do
      # Arrange: Get all Bandit endpoint configurations
      endpoints = [
        Application.get_env(:prismatic_web, PrismaticWeb.Endpoint),
        Application.get_env(:prismatic_api, PrismaticApi.Endpoint)
      ]

      for endpoint_config <- endpoints do
        http_config = endpoint_config[:http] || []

        # Act: Validate known Bandit options
        valid_bandit_options = [
          :ip, :port, :scheme, :cipher_suite, :keyfile, :certfile,
          :transport_options, :http_1_options, :http_2_options
        ]

        unknown_options = http_config
                         |> Keyword.keys()
                         |> Enum.reject(&(&1 in valid_bandit_options))

        # Assert: All options should be recognized by Bandit
        assert unknown_options == [],
               "Unknown Bandit options found: #{inspect(unknown_options)} in #{inspect(http_config)}"
      end
    end
  end

  describe "ESBuild configuration consistency" do
    test "no --splitting flag without ESM format" do
      # Arrange: Get watchers configuration
      watchers = Application.get_env(:prismatic_web, PrismaticWeb.Endpoint)[:watchers] || []

      esbuild_watcher = Enum.find(watchers, fn
        {Esbuild, :install_and_run, [_app, args]} ->
          "--splitting" in args
        _ -> false
      end)

      # Act & Assert: Should not find --splitting without --format=esm
      assert esbuild_watcher == nil,
             "ESBuild --splitting flag found but ESM format not configured. This causes build failures."
    end
  end
end
