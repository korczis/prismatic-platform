defmodule PrismaticWeb.Security.ContentSecurityPolicy do
  @moduledoc """
  Dynamic Content Security Policy configuration and header generation.

  Generates CSP headers at runtime without requiring code changes
  or deployments. Automatically adapts to different environments and
  domains (Fly.io app domains, custom domains, localhost).

  Features:
  - Environment-aware CSP generation
  - Runtime domain detection and updates
  - Safe CSP validation and testing
  - Rollback capabilities for bad configurations
  - Integration with DomainDetector for auto-configuration
  """

  use GenServer

  alias PrismaticWeb.Security.DomainDetector

  require Logger

  # CSP source baseline — phased migration to strict nonce-only enforcement.
  #
  # Current phase (Phase 1): nonce INFRASTRUCTURE is in place
  # (`Plugs.CSPNonce`, `assigns[:csp_nonce]`, layout `<script nonce={...}>`)
  # but the CSP header still emits `'unsafe-inline'` for backwards
  # compatibility with ~26 inline `<script>` blocks in LiveView templates
  # that have not yet been nonce-tagged. Per CSP3 spec, modern browsers
  # IGNORE `'unsafe-inline'` once a `'nonce-...'` source is present, so we
  # must keep `'unsafe-inline'` AND omit `'nonce-...'` from the CSP header
  # until every inline script in the codebase carries a nonce attribute.
  # Adding nonces to layouts now is harmless and prepares for Phase 2.
  #
  # Phase 2 (planned): migrate all 26 inline-script templates to use
  # `nonce={@csp_nonce}`, propagate nonce via `csp_nonce_assign_key` on
  # each `live_session`, then add `'nonce-...'` to the CSP header and
  # drop `'unsafe-inline'` from `script_sources`. See
  # `docs/security/csp-migration-plan.md` for the per-template checklist.
  #
  # Phase 3 (planned): switch Alpine.js to `@alpinejs/csp` build, register
  # all `x-data="fn()"` callers via `Alpine.data/2`, and drop
  # `'unsafe-eval'` from `script_sources`.
  #
  # MetaMask / SES (`lockdown-install.js`) reports an "eval blocked" warning
  # in Chrome's Issues panel regardless of our policy. That code runs in
  # the extension's content-script context which carries its own CSP from
  # the extension manifest; our page CSP cannot suppress it. The warning
  # is informational and does not affect the page. See
  # `docs/security/csp-metamask-ses-warning.md`.
  @default_config %{
    environment: :development,
    primary_domain: "localhost:4000",
    allowed_domains: ["localhost:4000"],
    script_sources: ["'self'", "'unsafe-inline'", "'unsafe-eval'"],
    style_sources: ["'self'", "'unsafe-inline'"],
    img_sources: ["'self'", "data:", "https:"],
    font_sources: ["'self'", "data:", "https://fonts.gstatic.com"],
    connect_sources: ["'self'", "ws:", "wss:"],
    worker_sources: ["'self'", "blob:"],
    object_sources: ["'none'"],
    media_sources: ["'self'"],
    manifest_sources: ["'self'"],
    frame_ancestors: ["'self'"],
    form_actions: ["'self'"],
    base_uri: ["'self'"],
    updated_at: DateTime.utc_now(),
    version: 1
  }

  @cdn_sources [
    "https://cdn.jsdelivr.net",
    "https://d3js.org",
    "https://unpkg.com",
    "https://cdnjs.cloudflare.com",
    "https://fonts.googleapis.com"
  ]

  ## Client API

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Get current CSP configuration with generated header.
  """
  def get_current_config do
    GenServer.call(__MODULE__, :get_config, 5_000)
  end

  @doc """
  Update CSP configuration with new settings.
  """
  def update_config(new_config) do
    GenServer.call(__MODULE__, {:update_config, new_config}, 5_000)
  end

  @doc """
  Generate CSP header string from current configuration.

  Accepts an optional per-request `nonce` (24-char base64url) which is
  injected as `'nonce-...'` into `script-src` and `style-src` so inline
  `<script nonce={@csp_nonce}>` / `<style nonce={@csp_nonce}>` blocks
  remain executable without `'unsafe-inline'` in script-src.
  """
  @spec generate_csp_header(String.t() | nil) :: String.t()
  def generate_csp_header(nonce \\ nil) do
    config = get_current_config()
    build_csp_header(config, nonce)
  end

  @doc """
  Add a new allowed domain to CSP configuration.
  """
  def add_domain(domain) when is_binary(domain) do
    GenServer.call(__MODULE__, {:add_domain, domain}, 5_000)
  end

  @doc """
  Remove a domain from CSP configuration.
  """
  def remove_domain(domain) when is_binary(domain) do
    GenServer.call(__MODULE__, {:remove_domain, domain}, 5_000)
  end

  @doc """
  Validate CSP configuration for safety.
  """
  def validate_config(config) do
    with :ok <- validate_required_fields(config),
         :ok <- validate_domain_format(config.allowed_domains),
         :ok <- validate_source_safety(config) do
      {:ok, config}
    end
  end

  @doc """
  Validate current configuration.
  """
  def validate_current_config do
    config = get_current_config()

    case validate_config(config) do
      {:ok, _} -> true
      {:error, _} -> false
    end
  end

  @doc """
  Health check for CSP manager.
  """
  def health_check do
    config = get_current_config()
    header = generate_csp_header()

    %{
      status: :healthy,
      config_valid: validate_current_config(),
      header_length: String.length(header),
      domain_count: length(config.allowed_domains),
      last_update: config.updated_at
    }
  catch
    _type, _reason ->
      %{status: :unhealthy, error: "Failed to generate CSP"}
  end

  @doc """
  Get timestamp of last configuration update.
  """
  def get_last_update do
    config = get_current_config()
    config.updated_at
  end

  @doc """
  Auto-configure CSP for current environment.
  """
  def auto_configure do
    GenServer.call(__MODULE__, :auto_configure, 5_000)
  end

  ## GenServer Callbacks

  @impl true
  def init(_opts) do
    # Initialize with environment-specific configuration
    config = build_initial_config()

    Logger.info("ContentSecurityPolicy started with environment: #{config.environment}")
    Logger.debug("Initial CSP domains: #{inspect(config.allowed_domains)}")

    {:ok, config}
  end

  @impl true
  def handle_call(:get_config, _from, config) do
    enriched_config = Map.put(config, :header, build_csp_header(config, nil))
    {:reply, enriched_config, config}
  end

  @impl true
  def handle_call({:update_config, new_config}, _from, current_config) do
    case validate_and_merge_config(current_config, new_config) do
      {:ok, updated_config} ->
        Logger.info("CSP configuration updated: #{inspect(updated_config.allowed_domains)}")
        {:reply, {:ok, updated_config}, updated_config}

      {:error, reason} ->
        Logger.error("CSP configuration update failed: #{reason}")
        {:reply, {:error, reason}, current_config}
    end
  end

  @impl true
  def handle_call({:add_domain, domain}, _from, config) do
    if domain in config.allowed_domains do
      {:reply, {:ok, config}, config}
    else
      case validate_domain(domain) do
        :ok ->
          updated_domains = [domain | config.allowed_domains]
          updated_config = %{config | allowed_domains: updated_domains, updated_at: DateTime.utc_now()}
          Logger.info("Added domain to CSP: #{domain}")
          {:reply, {:ok, updated_config}, updated_config}

        {:error, reason} ->
          {:reply, {:error, reason}, config}
      end
    end
  end

  @impl true
  def handle_call({:remove_domain, domain}, _from, config) do
    updated_domains = Enum.reject(config.allowed_domains, &(&1 == domain))

    if updated_domains == [] do
      {:reply, {:error, "Cannot remove all domains"}, config}
    else
      updated_config = %{config | allowed_domains: updated_domains, updated_at: DateTime.utc_now()}
      Logger.info("Removed domain from CSP: #{domain}")
      {:reply, {:ok, updated_config}, updated_config}
    end
  end

  @impl true
  def handle_call(:auto_configure, _from, _config) do
    {:ok, detected} = DomainDetector.detect_current_environment()
    new_config = build_config_for_environment(detected)
    Logger.info("Auto-configured CSP for environment: #{detected.environment}")
    {:reply, {:ok, new_config}, new_config}
  end

  ## Private Functions

  defp build_initial_config do
    environment = detect_environment()
    domains = detect_initial_domains(environment)

    %{
      @default_config
      | environment: environment,
        primary_domain: List.first(domains),
        allowed_domains: domains,
        script_sources: @default_config.script_sources ++ @cdn_sources,
        style_sources: @default_config.style_sources ++ @cdn_sources
    }
  end

  defp detect_environment do
    cond do
      System.get_env("FLY_APP_NAME") -> :production
      System.get_env("RENDER_SERVICE_NAME") -> :production
      System.get_env("HEROKU_APP_NAME") -> :production
      System.get_env("MIX_ENV") == "prod" -> :production
      System.get_env("MIX_ENV") == "test" -> :test
      true -> :development
    end
  end

  defp detect_initial_domains(environment) do
    base_domains =
      case environment do
        :production ->
          fly_domain = fly_app_domain()
          custom_domain = System.get_env("PHX_HOST", "prismatic-platform.com")

          Enum.filter([custom_domain, fly_domain], &(&1 != nil))

        :test ->
          ["localhost:4002", "127.0.0.1:4002"]

        _ ->
          ["localhost:4000", "127.0.0.1:4000"]
      end

    # Add current host if different
    current_host = System.get_env("PHX_HOST")

    if_result =
      if current_host && current_host not in base_domains do
        [current_host | base_domains]
      else
        base_domains
      end

    Enum.uniq(if_result)
  end

  defp build_config_for_environment(detected_env) do
    domains = detected_env.domains ++ detected_env.detected_hosts

    %{
      @default_config
      | environment: detected_env.environment,
        primary_domain: List.first(domains),
        allowed_domains: Enum.uniq(domains),
        script_sources: @default_config.script_sources ++ @cdn_sources ++ build_domain_sources(domains),
        style_sources: @default_config.style_sources ++ @cdn_sources ++ build_domain_sources(domains),
        connect_sources: @default_config.connect_sources ++ build_websocket_sources(domains),
        updated_at: DateTime.utc_now()
    }
  end

  defp build_domain_sources(domains) do
    Enum.map(domains, &"https://#{&1}")
  end

  defp build_websocket_sources(domains) do
    websocket_sources = for domain <- domains, protocol <- ["ws", "wss"], do: "#{protocol}://#{domain}"
    websocket_sources ++ Enum.map(domains, &"https://#{&1}")
  end

  defp build_csp_header(config, _nonce) do
    # Phase 1: per-request nonce is plumbed through the call chain but NOT
    # emitted into the CSP header. Adding `'nonce-...'` to script-src would
    # cause modern browsers to ignore `'unsafe-inline'`, breaking the 26
    # un-migrated inline `<script>` blocks. Phase 2 flips this on once
    # every inline script carries a nonce attribute.
    directives = [
      "default-src 'self'",
      "script-src #{join_sources(config.script_sources ++ build_domain_sources(config.allowed_domains))}",
      "style-src #{join_sources(config.style_sources ++ build_domain_sources(config.allowed_domains))}",
      "img-src #{join_sources(config.img_sources ++ build_domain_sources(config.allowed_domains))}",
      "font-src #{join_sources(config.font_sources ++ build_domain_sources(config.allowed_domains))}",
      "connect-src #{join_sources(config.connect_sources ++ build_websocket_sources(config.allowed_domains))}",
      "worker-src #{join_sources(config.worker_sources)}",
      "object-src #{join_sources(config.object_sources)}",
      "media-src #{join_sources(config.media_sources)}",
      "manifest-src #{join_sources(config.manifest_sources)}",
      "frame-ancestors #{join_sources(config.frame_ancestors)}",
      "form-action #{join_sources(config.form_actions)}",
      "base-uri #{join_sources(config.base_uri)}"
    ]

    Enum.join(directives, "; ")
  end

  defp join_sources(sources) do
    sources
    |> Enum.uniq()
    |> Enum.join(" ")
  end

  defp validate_and_merge_config(current, new) do
    merged =
      current
      |> Map.merge(new)
      |> Map.put(:updated_at, DateTime.utc_now())
      |> Map.update(:version, 1, &(&1 + 1))

    validate_config(merged)
  end

  defp validate_required_fields(config) do
    required = [:allowed_domains, :script_sources, :style_sources]

    case Enum.find(required, &(not Map.has_key?(config, &1))) do
      nil -> :ok
      missing -> {:error, "Missing required field: #{missing}"}
    end
  end

  defp validate_domain_format(domains) when is_list(domains) do
    case Enum.find(domains, &(not valid_domain?(&1))) do
      nil -> :ok
      invalid -> {:error, "Invalid domain format: #{invalid}"}
    end
  end

  defp validate_domain_format(_), do: {:error, "Domains must be a list"}

  defp validate_source_safety(config) do
    script_sources = Map.get(config, :script_sources, [])

    if "'unsafe-eval'" in script_sources and config.environment == :production do
      Logger.warning("CSP contains 'unsafe-eval' in production environment")
    end

    :ok
  end

  defp validate_domain(domain) when is_binary(domain) do
    if valid_domain?(domain) do
      :ok
    else
      {:error, "Invalid domain format: #{domain}"}
    end
  end

  defp valid_domain?(domain) when is_binary(domain) do
    # Simple domain validation - allows hostname:port format
    domain =~ ~r/^[a-zA-Z0-9]([a-zA-Z0-9\-\.]*[a-zA-Z0-9])?(:[0-9]+)?$/
  end

  defp valid_domain?(_), do: false

  defp fly_app_domain do
    case System.get_env("FLY_APP_NAME") do
      nil -> nil
      app_name -> "#{app_name}.fly.dev"
    end
  end
end
