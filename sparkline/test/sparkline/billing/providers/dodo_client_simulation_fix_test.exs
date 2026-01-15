defmodule Sparkline.Billing.Providers.DodoClientSimulationFixTest do
  use ExUnit.Case
  import ExUnit.CaptureLog
  alias Sparkline.Billing.Providers.DodoClient

  describe "CRITICAL PRODUCTION FIX: DODO_SIMULATE behavior" do
    setup do
      # Save original values
      original_simulate = System.get_env("DODO_SIMULATE")
      original_api_key = System.get_env("DODO_API_KEY")

      on_exit(fn ->
        # Restore original values
        if original_simulate do
          System.put_env("DODO_SIMULATE", original_simulate)
        else
          System.delete_env("DODO_SIMULATE")
        end

        if original_api_key do
          System.put_env("DODO_API_KEY", original_api_key)
        else
          System.delete_env("DODO_API_KEY")
        end
      end)

      workspace = %{id: "test-workspace-id"}
      package_details = %{product_id: "test-product", credits: 100}
      success_url = "https://example.com/success"
      cancel_url = "https://example.com/cancel"

      {:ok,
       workspace: workspace,
       package: package_details,
       success_url: success_url,
       cancel_url: cancel_url}
    end

    test "NEVER simulates when DODO_SIMULATE=false even without API key", %{
      workspace: workspace,
      package: package,
      success_url: success_url,
      cancel_url: cancel_url
    } do
      # Set DODO_SIMULATE=false and remove API key
      System.put_env("DODO_SIMULATE", "false")
      System.delete_env("DODO_API_KEY")

      # Should attempt real API and fail with proper error
      log =
        capture_log([level: :info], fn ->
          result = DodoClient.create_checkout_session(workspace, package, success_url, cancel_url)

          assert {:error, error} = result
          assert error.code == "misconfigured_dodo_api_key"
          assert error.message =~ "Dodo API key is not configured"
          assert error.details.simulate_disabled == true
        end)

      # Should log that it's attempting real API
      assert log =~ "Dodo checkout mode: will_simulate=false"
      assert log =~ "Simulation disabled, will attempt real API"
      refute log =~ "Creating simulated Dodo checkout session"
    end

    test "ONLY simulates when DODO_SIMULATE=true explicitly", %{
      workspace: workspace,
      package: package,
      success_url: success_url,
      cancel_url: cancel_url
    } do
      # Set DODO_SIMULATE=true and remove API key
      System.put_env("DODO_SIMULATE", "true")
      System.delete_env("DODO_API_KEY")

      log =
        capture_log([level: :info], fn ->
          result = DodoClient.create_checkout_session(workspace, package, success_url, cancel_url)

          assert {:ok, session} = result
          assert session["mode"] == "simulated"
          assert session["checkout_url"] =~ "checkout"
        end)

      # Should log simulation with correct reason
      assert log =~ "Creating simulated Dodo checkout session"
      assert log =~ "DODO_SIMULATE=true forces simulation"
    end

    test "simulates when no API key and DODO_SIMULATE is unset (backward compatibility)", %{
      workspace: workspace,
      package: package,
      success_url: success_url,
      cancel_url: cancel_url
    } do
      # Remove both DODO_SIMULATE and API key
      System.delete_env("DODO_SIMULATE")
      System.delete_env("DODO_API_KEY")

      log =
        capture_log([level: :info], fn ->
          result = DodoClient.create_checkout_session(workspace, package, success_url, cancel_url)

          assert {:ok, session} = result
          assert session["mode"] == "simulated"
        end)

      # Should log simulation due to missing API key
      assert log =~ "Creating simulated Dodo checkout session"
      assert log =~ "No API key configured"
    end

    @tag :skip
    test "uses real API when API key is present regardless of DODO_SIMULATE=false", %{
      workspace: workspace,
      package: package,
      success_url: success_url,
      cancel_url: cancel_url
    } do
      # Set DODO_SIMULATE=false and provide API key
      System.put_env("DODO_SIMULATE", "false")
      System.put_env("DODO_API_KEY", "test-api-key")

      log =
        capture_log([level: :info], fn ->
          # This will attempt real API call and fail (but that's expected in test)
          _result =
            DodoClient.create_checkout_session(workspace, package, success_url, cancel_url)
        end)

      # Should not log simulation
      refute log =~ "Creating simulated Dodo checkout session"
      assert log =~ "will_simulate=false"
    end

    test "respects DODO_SIMULATE=true even with API key present", %{
      workspace: workspace,
      package: package,
      success_url: success_url,
      cancel_url: cancel_url
    } do
      # Set DODO_SIMULATE=true AND provide API key
      System.put_env("DODO_SIMULATE", "true")
      System.put_env("DODO_API_KEY", "test-api-key")

      log =
        capture_log([level: :info], fn ->
          result = DodoClient.create_checkout_session(workspace, package, success_url, cancel_url)

          assert {:ok, session} = result
          assert session["mode"] == "simulated"
        end)

      # Should simulate due to explicit flag
      assert log =~ "Creating simulated Dodo checkout session"
      assert log =~ "DODO_SIMULATE=true forces simulation"
    end

    test "logs correct determination logic", %{
      workspace: workspace,
      package: package,
      success_url: success_url,
      cancel_url: cancel_url
    } do
      # Test with DODO_SIMULATE=false
      System.put_env("DODO_SIMULATE", "false")
      System.delete_env("DODO_API_KEY")

      log =
        capture_log([level: :info], fn ->
          _result =
            DodoClient.create_checkout_session(workspace, package, success_url, cancel_url)
        end)

      # Check detailed logging
      assert log =~ "Dodo checkout mode: will_simulate=false"
      assert log =~ "Simulation disabled, will attempt real API"
    end
  end
end
