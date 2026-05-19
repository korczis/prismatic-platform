# DOCS:OK
# KNOW:INTERNAL
# TACH:EXEMPT - Covered by adapter contract tests
defmodule Prismatic.PrismaticUI.Adapters.MCPAdapter do
  @moduledoc """
  Adapter exposing Prismatic MCP (Model Context Protocol) surface.

  Tries `PrismaticMcp.list_servers/0` and related canonical entry points.
  Falls back to demo provenance when the MCP umbrella app is not loaded.
  """
  @behaviour Prismatic.PrismaticUI.Behaviours.WidgetSource

  alias Prismatic.PrismaticUI.{MetricSnapshot, Provenance, WidgetContract}

  @candidate_modules [PrismaticMcp, PrismaticMcp.Registry, Prismatic.MCP]

  @impl true
  def id, do: :mcp_surface

  @impl true
  def label, do: "MCP surface"

  @impl true
  def family, do: :mcp

  @impl true
  def capabilities, do: [:refresh, :inspect, :select]

  @impl true
  def default_params, do: %{}

  @impl true
  def snapshot(_params) do
    case discover_mcp() do
      {:real, module, count} -> {:ok, real_contract(module, count)}
      :unavailable -> {:ok, demo_contract()}
    end
  end

  @impl true
  def handle_interaction(_event, state), do: {:ok, state}

  defp discover_mcp do
    Enum.find_value(@candidate_modules, :unavailable, fn module ->
      cond do
        Code.ensure_loaded?(module) and function_exported?(module, :list_servers, 0) ->
          safe_count(module, :list_servers, [])

        Code.ensure_loaded?(module) and function_exported?(module, :servers, 0) ->
          safe_count(module, :servers, [])

        true ->
          nil
      end
    end)
  end

  defp safe_count(module, fun, args) do
    try do
      count = apply(module, fun, args) |> Enum.count()
      {:real, module, count}
    rescue
      _e in [
        UndefinedFunctionError,
        ArgumentError,
        KeyError,
        MatchError,
        FunctionClauseError,
        RuntimeError,
        ErlangError
      ] ->
        nil
    end
  end

  defp real_contract(module, count) do
    provenance =
      Provenance.real(:mcp, "#{inspect(module)} discovery",
        source_module: module,
        confidence: 0.9
      )

    metric =
      MetricSnapshot.new(%{
        key: :mcp_server_count,
        label: "MCP servers",
        value: count,
        unit: nil,
        tone: :info,
        confidence: 0.9,
        formatter: :count,
        provenance: provenance
      })

    WidgetContract.new(%{
      id: :mcp_surface,
      key: "mcp.surface",
      title: "MCP · Server surface",
      subtitle: "Live MCP server registry",
      type: :metric_panel,
      family: :mcp,
      status: :ok,
      capabilities: capabilities(),
      provenance: provenance,
      confidence: 0.9,
      payload: %{metrics: [metric]},
      demo?: false
    })
  end

  defp demo_contract do
    provenance =
      Provenance.demo("MCP registry not loaded",
        source_module: __MODULE__,
        warnings: [
          "Tried #{inspect(@candidate_modules)} — none exposed list_servers/0 or servers/0."
        ]
      )

    metric =
      MetricSnapshot.new(%{
        key: :mcp_server_count,
        label: "MCP servers",
        value: 14,
        unit: nil,
        tone: :warn,
        confidence: 0.0,
        formatter: :count,
        provenance: provenance
      })

    WidgetContract.new(%{
      id: :mcp_surface,
      key: "mcp.surface",
      title: "MCP · Server surface",
      subtitle: "Demo fallback — MCP adapter not wired",
      type: :metric_panel,
      family: :mcp,
      status: :ok,
      capabilities: capabilities(),
      provenance: provenance,
      confidence: 0.0,
      payload: %{metrics: [metric]},
      demo?: true
    })
  end
end
