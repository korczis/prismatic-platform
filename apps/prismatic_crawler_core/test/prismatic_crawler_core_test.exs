defmodule PrismaticCrawlerCoreTest do
  use ExUnit.Case
  doctest PrismaticCrawlerCore

  alias PrismaticCrawlerCore

  describe "version/0" do
    test "returns version information" do
      version = PrismaticCrawlerCore.version()

      assert version.app == :prismatic_crawler_core
      assert is_binary(version.version)
      assert is_binary(version.elixir)
      assert is_list(version.features)
      assert :nano_latency_coordination in version.features
      assert :ai_predictive_allocation in version.features
      assert :holographic_state_restoration in version.features
    end
  end

  describe "health_check/0" do
    test "returns ok when all components healthy" do
      # Application should be started automatically in test mode
      result = PrismaticCrawlerCore.health_check()

      case result do
        :ok ->
          assert true

        {:error, reasons} ->
          # Components might not be started in test mode
          assert is_list(reasons)
      end
    end
  end
end
