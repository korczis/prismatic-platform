#!/usr/bin/env elixir

# HAWKEYE Beta Customer Setup Script
# Run with: mix run scripts/setup_hawkeye_beta.exs

defmodule HawkeyeBetaSetup do
  @moduledoc """
  Sets up beta customers and generates credentials for HAWKEYE MVP v1.0.

  Creates 3 beta customers:
  1. TechStartup Demo (Starter tier)
  2. SaaS Company Beta (Growth tier)
  3. Enterprise Corp Test (Enterprise tier)
  """

  require Logger

  def run do
    Logger.info("🚀 HAWKEYE Beta Customer Setup Starting...")

    # Ensure application is started
    {:ok, _} = Application.ensure_all_started(:prismatic)

    # Run migrations first
    Logger.info("📊 Running database migrations...")
    run_migrations()

    # Create beta customers
    Logger.info("👥 Creating beta customers...")
    case Prismatic.Hawkeye.setup_beta_customers() do
      {:ok, results} ->
        Logger.info("✅ Beta customers created successfully!\n")
        display_results(results)
        save_credentials(results)

      {:error, reason} ->
        Logger.error("❌ Failed to create beta customers: #{inspect(reason)}")
        System.halt(1)
    end

    Logger.info("\n✨ HAWKEYE Beta Setup Complete!")
    Logger.info("📚 Documentation: docs/hawkeye/BETA_INTEGRATION_GUIDE.md")
    Logger.info("🔗 Dashboard: https://prismatic.fly.dev/hawkeye")
  end

  defp run_migrations do
    Ecto.Migrator.run(Prismatic.Repo, [
      "apps/prismatic/priv/repo/migrations/20251217000000_create_hawkeye_customer_tables.exs"
    ], :up, all: true)
  end

  defp display_results(results) do
    IO.puts("\n" <> String.duplicate("=", 80))
    IO.puts("HAWKEYE BETA CUSTOMER CREDENTIALS")
    IO.puts(String.duplicate("=", 80))

    Enum.each(results, fn result ->
      if result.success do
        IO.puts("\n📦 #{result.company} (#{result.tier} tier)")
        IO.puts(String.duplicate("-", 40))
        IO.puts("API Key:         #{result.api_key}")
        IO.puts("API Secret:      #{result.api_secret}")
        IO.puts("Beacon ID:       #{result.beacon_script_id}")

        # Display beacon integration code
        IO.puts("\n🔧 Integration Code:")
        IO.puts("```html")
        IO.puts(generate_beacon_script(result))
        IO.puts("```")
      else
        IO.puts("\n❌ Failed to create #{result.company}: #{result.error}")
      end
    end)

    IO.puts("\n" <> String.duplicate("=", 80))
  end

  defp generate_beacon_script(result) do
    """
    <!-- HAWKEYE Beacon for #{result.company} -->
    <script>
      (function() {
        var script = document.createElement('script');
        script.src = 'https://prismatic.fly.dev/beacon/#{result.beacon_script_id}/beacon.js';
        script.async = true;
        script.setAttribute('data-api-key', '#{result.api_key}');
        script.setAttribute('data-domain', window.location.hostname);
        document.head.appendChild(script);
      })();
    </script>
    """
  end

  defp save_credentials(results) do
    # Save credentials to a secure file
    timestamp = DateTime.utc_now() |> DateTime.to_iso8601() |> String.replace(":", "-")
    filename = "hawkeye_beta_credentials_#{timestamp}.json"
    filepath = Path.join(["tmp", filename])

    File.mkdir_p!("tmp")

    credentials = Enum.map(results, fn r ->
      if r.success do
        %{
          company: r.company,
          tier: r.tier,
          api_key: r.api_key,
          api_secret: r.api_secret,
          beacon_script_id: r.beacon_script_id,
          dashboard_url: "https://prismatic.fly.dev/hawkeye",
          api_base_url: "https://prismatic.fly.dev/api/hawkeye"
        }
      end
    end)
    |> Enum.filter(&(&1 != nil))

    json = Jason.encode!(credentials, pretty: true)
    File.write!(filepath, json)

    Logger.info("\n💾 Credentials saved to: #{filepath}")
    Logger.info("⚠️  IMPORTANT: Store these credentials securely and delete the file!")
  end
end

# Run the setup
HawkeyeBetaSetup.run()