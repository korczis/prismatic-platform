defmodule RouteTestingSupreme.Discovery do
  @moduledoc """
  Route discovery module for ARCHER SUPREME route testing enforcement.
  Discovers all routes across the Prismatic platform umbrella applications.
  """

  require Logger
  alias Phoenix.Router

  @doc """
  Discover all routes across the platform.
  Scans all router modules and extracts route information.
  """
  def discover do
    Logger.info("🔍 Discovering all routes across platform...")

    routes = []
    |> discover_prismatic_web_routes()
    |> discover_prismatic_dark_routes()
    |> discover_prismatic_ir_pvm_routes()
    |> discover_other_app_routes()

    route_count = length(routes)
    Logger.info("✅ Discovery complete: #{route_count} routes found")

    # Store discovery results for analysis
    File.mkdir_p!("tmp/route_testing_supreme")
    discovery_data = %{
      timestamp: DateTime.utc_now(),
      total_routes: route_count,
      routes: routes,
      breakdown: route_breakdown(routes)
    }

    File.write!(
      "tmp/route_testing_supreme/discovery.json",
      Jason.encode!(discovery_data, pretty: true)
    )

    :ok
  end

  @doc """
  Discover routes from PrismaticWeb.Router (main application).
  This contains 391 LiveView routes + 253 API routes.
  """
  def discover_prismatic_web_routes(routes) do
    Logger.info("📡 Scanning PrismaticWeb.Router...")

    try do
      web_routes = PrismaticWeb.Router.__routes__()
      |> Enum.map(&normalize_route/1)
      |> Enum.filter(&valid_route?/1)

      Logger.info("✅ PrismaticWeb: #{length(web_routes)} routes discovered")
      routes ++ web_routes
    rescue
      error ->
        Logger.warning("⚠️ Could not scan PrismaticWeb.Router: #{inspect(error)}")
        routes
    end
  end

  @doc """
  Discover routes from PrismaticDark.Router (educational dashboard).
  Contains 4 LiveView routes.
  """
  def discover_prismatic_dark_routes(routes) do
    Logger.info("📡 Scanning PrismaticDark.Router...")

    try do
      dark_routes = PrismaticDarkWeb.Router.__routes__()
      |> Enum.map(&normalize_route/1)
      |> Enum.filter(&valid_route?/1)

      Logger.info("✅ PrismaticDark: #{length(dark_routes)} routes discovered")
      routes ++ dark_routes
    rescue
      error ->
        Logger.warning("⚠️ Could not scan PrismaticDark.Router: #{inspect(error)}")
        routes
    end
  end

  @doc """
  Discover routes from PrismaticIrPvmWeb.Router (workflow management).
  Contains 4 LiveView routes.
  """
  def discover_prismatic_ir_pvm_routes(routes) do
    Logger.info("📡 Scanning PrismaticIrPvmWeb.Router...")

    try do
      ir_pvm_routes = PrismaticIrPvmWebWeb.Router.__routes__()
      |> Enum.map(&normalize_route/1)
      |> Enum.filter(&valid_route?/1)

      Logger.info("✅ PrismaticIrPvm: #{length(ir_pvm_routes)} routes discovered")
      routes ++ ir_pvm_routes
    rescue
      error ->
        Logger.warning("⚠️ Could not scan PrismaticIrPvmWeb.Router: #{inspect(error)}")
        routes
    end
  end

  @doc """
  Discover routes from other umbrella applications.
  Scans for additional router modules.
  """
  def discover_other_app_routes(routes) do
    Logger.info("📡 Scanning other application routers...")

    # List of known router modules to check
    other_routers = [
      # Add any other router modules discovered in apps/
    ]

    additional_routes = other_routers
    |> Enum.flat_map(fn router_module ->
      try do
        router_module.__routes__()
        |> Enum.map(&normalize_route/1)
        |> Enum.filter(&valid_route?/1)
      rescue
        _ -> []
      end
    end)

    if length(additional_routes) > 0 do
      Logger.info("✅ Other apps: #{length(additional_routes)} routes discovered")
    end

    routes ++ additional_routes
  end

  @doc """
  Normalize a Phoenix route into our standard format.
  """
  def normalize_route(route_info) do
    %{
      method: route_info.verb |> to_string() |> String.upcase(),
      path: route_info.path,
      controller: route_info.plug,
      action: route_info.opts,
      app: determine_app(route_info),
      type: determine_route_type(route_info),
      auth_required: requires_authentication?(route_info.path),
      criticality: determine_criticality(route_info.path),
      parameters: extract_parameters(route_info.path)
    }
  end

  @doc """
  Determine which app a route belongs to based on its controller/plug.
  """
  def determine_app(route_info) do
    case to_string(route_info.plug) do
      "PrismaticWeb." <> _ -> :prismatic_web
      "PrismaticDarkWeb." <> _ -> :prismatic_dark
      "PrismaticIrPvmWebWeb." <> _ -> :prismatic_ir_pvm_web
      _ -> :other
    end
  end

  @doc """
  Determine the type of route (LiveView, API, static, etc.).
  """
  def determine_route_type(route_info) do
    controller_name = to_string(route_info.plug)

    cond do
      String.contains?(controller_name, "Live") -> :liveview
      String.contains?(route_info.path, "/api/") -> :api
      String.contains?(controller_name, "Controller") -> :controller
      route_info.path == "/metrics" -> :metrics
      route_info.path in ["/", "/health", "/health.json"] -> :health
      true -> :static
    end
  end

  @doc """
  Determine if a route requires authentication.
  """
  def requires_authentication?(path) do
    public_paths = [
      "/",
      "/home",
      "/labs",
      "/contact",
      "/landing-enhanced",
      "/osint-dossier",
      "/corporate-dd",
      "/hr-screening",
      "/users/register",
      "/users/log_in",
      "/login",
      "/api/health",
      "/api/health.json",
      "/metrics"
    ]

    not Enum.any?(public_paths, fn public_path ->
      String.starts_with?(path, public_path)
    end)
  end

  @doc """
  Determine the criticality level of a route.
  """
  def determine_criticality(path) do
    critical_paths = RouteTestingSupreme.critical_routes()
    high_value_paths = RouteTestingSupreme.high_value_routes()

    cond do
      path in critical_paths or Enum.any?(critical_paths, &String.starts_with?(path, &1)) ->
        :critical

      path in high_value_paths or Enum.any?(high_value_paths, &String.starts_with?(path, &1)) ->
        :high_value

      String.starts_with?(path, "/api/") ->
        :api_important

      String.contains?(path, "admin") or String.contains?(path, "settings") ->
        :admin

      true ->
        :normal
    end
  end

  @doc """
  Extract parameters from route path.
  """
  def extract_parameters(path) do
    Regex.scan(~r/:([a-zA-Z_]+)/, path)
    |> Enum.map(fn [_, param] -> param end)
  end

  @doc """
  Check if a route is valid and should be tested.
  """
  def valid_route?(route) do
    # Filter out internal/system routes that shouldn't be tested
    not (route.path in ["/*path", "/ws", "/live/websocket"])
  end

  @doc """
  Generate breakdown statistics of discovered routes.
  """
  def route_breakdown(routes) do
    %{
      by_type: Enum.group_by(routes, & &1.type) |> Enum.map(fn {k, v} -> {k, length(v)} end),
      by_app: Enum.group_by(routes, & &1.app) |> Enum.map(fn {k, v} -> {k, length(v)} end),
      by_criticality: Enum.group_by(routes, & &1.criticality) |> Enum.map(fn {k, v} -> {k, length(v)} end),
      by_auth: Enum.group_by(routes, & &1.auth_required) |> Enum.map(fn {k, v} -> {k, length(v)} end),
      total_with_params: Enum.count(routes, &(length(&1.parameters) > 0)),
      total_critical: Enum.count(routes, &(&1.criticality == :critical)),
      total_api: Enum.count(routes, &(&1.type == :api)),
      total_liveview: Enum.count(routes, &(&1.type == :liveview))
    }
  end
end
