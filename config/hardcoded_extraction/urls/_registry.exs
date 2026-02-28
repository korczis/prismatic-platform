import Config

# URL Configuration Registry
# Mycelial Node: URLs > Registry
#
# This module serves as the coordination point for all URL-related
# configuration nodes. It imports all URL modules and provides
# metadata about the URL configuration network.

# Import all URL configuration modules
import_config "base.exs"
import_config "api_endpoints.exs"
import_config "external_services.exs"
import_config "security.exs"

# Registry metadata for mycelial network
config :prismatic, :urls_registry,
  # Network topology
  __metadata__: %{
    registry_id: :urls_registry,
    category: :urls,
    version: "2.0.0",
    description: "Mycelial registry for URL configurations"
  },

  # Registered nodes in the URL network
  nodes: [
    :urls_base,
    :urls_api,
    :urls_external,
    :urls_security
  ],

  # Dependency graph (for loading order)
  dependencies: %{
    urls_base: [],
    urls_api: [:urls_base],
    urls_external: [],
    urls_security: [:urls_base]
  },

  # Node priorities (for loading order)
  priorities: %{
    urls_base: :critical,      # Load first - foundational
    urls_security: :critical,  # Load second - security is critical
    urls_api: :high,          # Load third - application APIs
    urls_external: :normal     # Load last - external dependencies
  },

  # Load strategies per node
  load_strategies: %{
    urls_base: :eager,        # Always load immediately
    urls_api: :eager,         # Always load immediately
    urls_security: :eager,    # Always load immediately
    urls_external: :lazy      # Load on first access
  },

  # Health check configuration
  health_checks: %{
    enabled: true,
    interval_ms: 30_000,      # Check every 30 seconds
    nodes_to_check: [:urls_external]  # Only check external URLs
  },

  # Validation configuration
  validation: %{
    enabled: true,
    on_load: true,            # Validate when configuration loads
    on_access: false,         # Don't validate on every access (performance)
    strict_mode: Mix.env() != :dev  # Strict validation except in dev
  }

# URL resolution helpers for the entire network
config :prismatic, :urls_resolver,
  # Resolve any URL by path
  resolve: fn path_list when is_list(path_list) ->
    [category | rest] = path_list
    category_config = Application.get_env(:prismatic, :"urls_#{category}", %{})

    Enum.reduce(rest, category_config, fn key, acc ->
      Map.get(acc, key)
    end)
  end,

  # Get full URL from base + endpoint
  build_full_url: fn endpoint ->
    base = Application.get_env(:prismatic, :urls_base)[:base_url]
    "#{base}#{endpoint}"
  end,

  # Check if URL is external
  is_external?: fn url ->
    base = Application.get_env(:prismatic, :urls_base)[:base_url]
    not String.starts_with?(url, base)
  end,

  # Get all URLs for a category
  get_category: fn category ->
    Application.get_env(:prismatic, :"urls_#{category}", %{})
  end,

  # Find URLs by tag
  find_by_tag: fn tag ->
    registry = Application.get_env(:prismatic, :urls_registry)
    nodes = registry[:nodes]

    Enum.flat_map(nodes, fn node ->
      config = Application.get_env(:prismatic, node, %{})
      metadata = config[:__metadata__] || %{}

      if tag in (metadata[:tags] || []) do
        [{node, config}]
      else
        []
      end
    end)
  end

# Network telemetry configuration
config :prismatic, :urls_telemetry,
  events: [
    :url_accessed,
    :url_resolved,
    :url_validation_failed,
    :external_service_unreachable
  ],

  # Telemetry metadata
  metadata: %{
    network: :urls,
    version: "2.0.0",
    node_count: 4
  }

# Migration helper for legacy URL access patterns
config :prismatic, :urls_migration,
  # Map old configuration keys to new network paths
  legacy_mappings: %{
    base_url: [:base, :base_url],
    api_url: [:api, :mcp_base],
    health_url: [:api, :health],
    meilisearch_url: [:external, :meilisearch]
  },

  # Compatibility shim (provides old interface)
  compat_shim: fn old_key ->
    mapping = Application.get_env(:prismatic, :urls_migration)[:legacy_mappings]
    path = Map.get(mapping, old_key)

    if path do
      resolver = Application.get_env(:prismatic, :urls_resolver)[:resolve]
      resolver.(path)
    else
      nil
    end
  end
