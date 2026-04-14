defmodule PrismaticWeb.SwaggerUIController do
  @moduledoc """
  Custom Swagger UI controller wired into the platform design system.

  Renders a branded Swagger UI page that loads the platform's bundled
  `app.css`/`app.js` (Tailwind + Flowbite + Alpine.js), so it stays consistent
  with the rest of the hub. SwaggerUI-specific overrides live in
  `assets/css/swagger_ui.css` rather than inline `<style>` blocks (FLLM).
  """

  use PrismaticWeb, :controller

  require Logger

  @doc """
  Renders the custom Swagger UI page.

  Features:
  - Prismatic Platform branding (gradient logo, header)
  - Tailwind utility classes (no custom classes, no inline styles)
  - Flowbite design tokens, Alpine.js for interactive bits
  - Always-dark theme (matches root layout)
  - Responsive layout via Tailwind breakpoints
  """
  @spec index(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def index(conn, _params) do
    base_url = conn |> Phoenix.Controller.current_url() |> String.replace(~r{/swaggerui/?$}, "")
    spec_url = base_url <> "/api/openapi"

    render(conn, :index,
      spec_url: spec_url,
      page_title: "API Documentation",
      platform_stats: platform_stats()
    )
  end

  # Collect live tool/agent counts for the header badges. All counts are
  # optional — we return 0 rather than crashing if a registry is not loaded
  # (e.g. during compile or if the umbrella app isn't started).
  @spec platform_stats() :: %{osint_tools: integer(), mcp_tools: integer(), agents: integer()}
  defp platform_stats do
    %{
      osint_tools: safe_count(PrismaticOsintCore.ToolRegistry, :count_tools, 0),
      mcp_tools: mcp_tool_count(),
      agents: safe_count(PrismaticAgents.AgentRegistry, :count_agents, 0)
    }
  end

  @spec safe_count(module(), atom(), integer()) :: integer()
  defp safe_count(mod, fun, default) do
    if Code.ensure_loaded?(mod) and function_exported?(mod, fun, 0) do
      case apply(mod, fun, []) do
        n when is_integer(n) -> n
        {:ok, n} when is_integer(n) -> n
        _ -> default
      end
    else
      default
    end
  rescue
    e in [ArgumentError, RuntimeError, UndefinedFunctionError] ->
      Logger.debug("[SwaggerUI] safe_count failed: #{Exception.message(e)}")
      default
  catch
    :exit, _ -> default
  end

  @spec mcp_tool_count() :: integer()
  defp mcp_tool_count do
    if Code.ensure_loaded?(Prismatic.MCP.Executor) and
         function_exported?(Prismatic.MCP.Executor, :list_tools, 0) do
      case apply(Prismatic.MCP.Executor, :list_tools, []) do
        tools when is_list(tools) -> length(tools)
        _ -> 0
      end
    else
      0
    end
  rescue
    e in [ArgumentError, RuntimeError, UndefinedFunctionError] ->
      Logger.debug("[SwaggerUI] mcp_tool_count failed: #{Exception.message(e)}")
      0
  catch
    :exit, _ -> 0
  end
end
