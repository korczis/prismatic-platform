defmodule PrismaticBrowser.Application do
  @moduledoc """
  The PrismaticBrowser Application.

  Starts and supervises the browser automation system including:
  - BrowserPool for managing Playwright browser instances
  - Telemetry for monitoring automation performance
  """

  use Application

  require Logger

  @impl true
  @spec start(term(), term()) :: term()
  @impl true
  def start(_type, _args) do
    children = [
      # Browser pool for managing Playwright instances
      {PrismaticBrowser.BrowserPool,
       pool_size: browser_pool_size(),
       headless: headless?(),
       timeout: browser_timeout()},

      # Telemetry reporter for monitoring
      PrismaticBrowser.Telemetry
    ]

    opts = [strategy: :one_for_one, name: PrismaticBrowser.Supervisor]

    Logger.info("Starting PrismaticBrowser application")
    Logger.info("Browser pool size: #{browser_pool_size()}")
    Logger.info("Headless mode: #{headless?()}")

    Supervisor.start_link(children, opts)
  end

  defp browser_pool_size do
    Application.get_env(:prismatic_browser, :pool_size, 3)
  end

  defp headless? do
    Application.get_env(:prismatic_browser, :headless, true)
  end

  defp browser_timeout do
    Application.get_env(:prismatic_browser, :timeout, 30_000)
  end
end
