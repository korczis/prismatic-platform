# Emergency WebSocket Validation Script
# Run with: mix run scripts/validate-production-websockets.ex

# Import required modules
import Config

require Logger

defmodule ProductionWebSocketValidator do
  @moduledoc """
  Emergency validation script to verify all WebSocket-related configurations
  are properly set for production deployment.
  """

  def run do
    Logger.info("🚨 EMERGENCY WEBSOCKET VALIDATION")
    Logger.info("==================================")

    validate_live_view_salt()
    validate_phx_host()
    validate_check_origin()
    validate_endpoint_config()
    validate_pubsub_config()
    validate_secret_key_base()

    Logger.info("")
    Logger.info("✅ VALIDATION COMPLETE")
    Logger.info("======================")
  end

  defp validate_live_view_salt do
    Logger.info("1️⃣  Validating LiveView signing salt...")

    case System.get_env("LIVE_VIEW_SIGNING_SALT") do
      nil ->
        Logger.warning("⚠️  LIVE_VIEW_SIGNING_SALT not set - using fallback")
        salt = Application.get_env(:prismatic_web, PrismaticWeb.Endpoint)[:live_view][:signing_salt]
        Logger.info("📝 Using fallback salt: #{String.length(salt || "")} characters")

      salt when byte_size(salt) < 8 ->
        Logger.error("❌ LIVE_VIEW_SIGNING_SALT too short: #{byte_size(salt)} characters")

      salt ->
        Logger.info("✅ LIVE_VIEW_SIGNING_SALT configured: #{String.length(salt)} characters")
    end
  end

  defp validate_phx_host do
    Logger.info("2️⃣  Validating PHX_HOST configuration...")

    case System.get_env("PHX_HOST") do
      nil ->
        Logger.warning("⚠️  PHX_HOST not set - using runtime default")

      host when host in ["localhost", "127.0.0.1"] ->
        Logger.warning("⚠️  PHX_HOST set to development value: #{host}")

      host ->
        Logger.info("✅ PHX_HOST configured for production: #{host}")
    end
  end

  defp validate_check_origin do
    Logger.info("3️⃣  Validating check_origin configuration...")

    endpoint_config = Application.get_env(:prismatic_web, PrismaticWeb.Endpoint)
    check_origin = endpoint_config[:check_origin]

    if check_origin do
      Logger.info("✅ check_origin configured with #{length(check_origin)} patterns")
      Enum.each(check_origin, fn pattern ->
        Logger.info("   - #{pattern}")
      end)
    else
      Logger.warning("⚠️  check_origin not configured")
    end
  end

  defp validate_endpoint_config do
    Logger.info("4️⃣  Validating endpoint configuration...")

    endpoint_config = Application.get_env(:prismatic_web, PrismaticWeb.Endpoint)

    # Check URL config
    url_config = endpoint_config[:url]
    if url_config[:scheme] == "https" do
      Logger.info("✅ HTTPS scheme configured")
    else
      Logger.warning("⚠️  HTTPS not configured")
    end

    # Check server config
    if endpoint_config[:server] do
      Logger.info("✅ Server enabled")
    else
      Logger.warning("⚠️  Server not enabled")
    end
  end

  defp validate_pubsub_config do
    Logger.info("5️⃣  Validating PubSub configuration...")

    endpoint_config = Application.get_env(:prismatic_web, PrismaticWeb.Endpoint)
    pubsub_server = endpoint_config[:pubsub_server]

    if pubsub_server == Prismatic.PubSub do
      Logger.info("✅ PubSub server configured: #{pubsub_server}")

      # Test PubSub availability
      case GenServer.whereis(Prismatic.PubSub) do
        nil ->
          Logger.warning("⚠️  PubSub server not running")

        pid when is_pid(pid) ->
          Logger.info("✅ PubSub server running: #{inspect(pid)}")
      end
    else
      Logger.error("❌ Incorrect PubSub server: #{inspect(pubsub_server)}")
    end
  end

  defp validate_secret_key_base do
    Logger.info("6️⃣  Validating SECRET_KEY_BASE...")

    case System.get_env("SECRET_KEY_BASE") do
      nil ->
        Logger.warning("⚠️  SECRET_KEY_BASE not set in environment")

        # Check endpoint config
        endpoint_config = Application.get_env(:prismatic_web, PrismaticWeb.Endpoint)
        secret = endpoint_config[:secret_key_base]

        if secret && String.length(secret) >= 64 do
          Logger.info("✅ SECRET_KEY_BASE configured in endpoint: #{String.length(secret)} characters")
        else
          Logger.error("❌ SECRET_KEY_BASE too short or missing")
        end

      secret when byte_size(secret) < 64 ->
        Logger.error("❌ SECRET_KEY_BASE too short: #{byte_size(secret)} characters")

      secret ->
        Logger.info("✅ SECRET_KEY_BASE configured: #{String.length(secret)} characters")
    end
  end
end

# Run the validation
ProductionWebSocketValidator.run()