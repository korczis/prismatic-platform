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
  @doc """
  Executes start.

iex> PrismaticBrowser.Application.start(arg_1, arg_1)
    result

iex> PrismaticBrowser.Application.start(arg_2, arg_2)
    result

iex> PrismaticBrowser.Application.start(arg_3, arg_3)
    result
  """
  def start(_type, _args) do
    # ARCHER SUPREME HAWKEYE_MODE: Skip browser automation in lightweight mode
    if System.get_env("PRISMATIC_MODE") == "hawkeye" do
      Logger.info("HAWKEYE_MODE: Skipping PrismaticBrowser - not needed for Visitor Intelligence")
      # Return minimal supervisor instead of :ignore to keep Mix happy
      Supervisor.start_link([], strategy: :one_for_one, name: PrismaticBrowser.Supervisor)
    else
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
