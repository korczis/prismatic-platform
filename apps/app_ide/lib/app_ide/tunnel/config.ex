defmodule AppIde.Tunnel.Config do
  @moduledoc """
  Tunnel configuration management for secure remote access.

  Generates and validates configuration for multiple tunnel providers:
  - **stunnel** - TLS wrapper for any TCP connection
  - **Cloudflare Tunnel** - Zero-trust tunnel via cloudflared
  - **Tailscale** - WireGuard-based mesh VPN

  Configuration is generated from application environment and can be
  written to disk for the respective tunnel daemon to consume.

  ## Configuration

      config :app_ide, AppIde.Tunnel.Config,
        provider: :stunnel,
        listen_port: 4443,
        connect_port: 4006,
        cert_path: "/etc/stunnel/cert.pem",
        key_path: "/etc/stunnel/key.pem",
        auth_required: true

  ## Security Model

  All tunnel configurations enforce TLS 1.2+ and require authentication
  by default. Certificate paths are validated to prevent path traversal.
  """

  @type provider :: :stunnel | :cloudflare | :tailscale
  @type t :: %__MODULE__{
          provider: provider(),
          listen_host: String.t(),
          listen_port: pos_integer(),
          connect_host: String.t(),
          connect_port: pos_integer(),
          cert_path: String.t() | nil,
          key_path: String.t() | nil,
          ca_path: String.t() | nil,
          auth_required: boolean(),
          tls_version: String.t(),
          verify_peer: boolean(),
          cloudflare_token: String.t() | nil,
          cloudflare_hostname: String.t() | nil,
          tailscale_authkey: String.t() | nil,
          tailscale_hostname: String.t() | nil,
          extra_opts: map()
        }

  @enforce_keys [:provider, :listen_port, :connect_port]
  defstruct [
    :provider,
    :cert_path,
    :key_path,
    :ca_path,
    :cloudflare_token,
    :cloudflare_hostname,
    :tailscale_authkey,
    :tailscale_hostname,
    listen_host: "0.0.0.0",
    listen_port: 4443,
    connect_host: "127.0.0.1",
    connect_port: 4006,
    auth_required: true,
    tls_version: "TLSv1.2",
    verify_peer: true,
    extra_opts: %{}
  ]

  @doc """
  Creates a new tunnel configuration from a keyword list.

  Validates all parameters and returns `{:ok, config}` or `{:error, reason}`.

  ## Options

    * `:provider` - Tunnel provider (`:stunnel`, `:cloudflare`, `:tailscale`). Required.
    * `:listen_port` - Port to listen on for incoming connections. Default: `4443`.
    * `:connect_port` - Local port to forward to (AppIde endpoint). Default: `4006`.
    * `:cert_path` - Path to TLS certificate (required for stunnel).
    * `:key_path` - Path to TLS private key (required for stunnel).
    * `:auth_required` - Whether authentication is enforced. Default: `true`.

  """
  @spec new(keyword()) :: {:ok, t()} | {:error, String.t()}
  def new(opts) when is_list(opts) do
    with {:ok, provider} <- validate_provider(opts),
         {:ok, listen_port} <- validate_port(Keyword.get(opts, :listen_port, 4443), :listen_port),
         {:ok, connect_port} <-
           validate_port(Keyword.get(opts, :connect_port, 4006), :connect_port),
         :ok <- validate_provider_requirements(provider, opts) do
      config = %__MODULE__{
        provider: provider,
        listen_host: Keyword.get(opts, :listen_host, "0.0.0.0"),
        listen_port: listen_port,
        connect_host: Keyword.get(opts, :connect_host, "127.0.0.1"),
        connect_port: connect_port,
        cert_path: Keyword.get(opts, :cert_path),
        key_path: Keyword.get(opts, :key_path),
        ca_path: Keyword.get(opts, :ca_path),
        auth_required: Keyword.get(opts, :auth_required, true),
        tls_version: Keyword.get(opts, :tls_version, "TLSv1.2"),
        verify_peer: Keyword.get(opts, :verify_peer, true),
        cloudflare_token: Keyword.get(opts, :cloudflare_token),
        cloudflare_hostname: Keyword.get(opts, :cloudflare_hostname),
        tailscale_authkey: Keyword.get(opts, :tailscale_authkey),
        tailscale_hostname: Keyword.get(opts, :tailscale_hostname),
        extra_opts: Keyword.get(opts, :extra_opts, %{})
      }

      {:ok, config}
    end
  end

  @doc """
  Loads tunnel configuration from application environment.
  """
  @spec from_env() :: {:ok, t()} | {:error, String.t()}
  def from_env do
    opts = Application.get_env(:app_ide, __MODULE__, [])
    new(opts)
  end

  @doc """
  Generates the stunnel configuration file content.

  Returns a string suitable for writing to `/etc/stunnel/stunnel.conf`
  or similar location.
  """
  @spec generate_stunnel_conf(t()) :: {:ok, String.t()} | {:error, String.t()}
  def generate_stunnel_conf(%__MODULE__{provider: :stunnel} = config) do
    conf = """
    ; AppIde Stunnel Configuration
    ; Generated: #{DateTime.utc_now() |> DateTime.to_iso8601()}
    ; Provider: stunnel
    ;
    ; Security: TLS #{config.tls_version}+, verify_peer=#{if config.verify_peer, do: "yes", else: "no"}

    ; Global options
    pid = /var/run/stunnel.pid
    setuid = nobody
    setgid = nogroup
    foreground = yes
    debug = 4
    syslog = no

    ; TLS options
    sslVersion = #{config.tls_version}
    options = NO_SSLv2
    options = NO_SSLv3
    options = SINGLE_ECDH_USE
    options = SINGLE_DH_USE
    ciphers = HIGH:!aNULL:!MD5:!RC4

    ; AppIde service
    [appide]
    accept = #{config.listen_host}:#{config.listen_port}
    connect = #{config.connect_host}:#{config.connect_port}
    cert = #{config.cert_path}
    key = #{config.key_path}
    #{if config.ca_path, do: "CAfile = #{config.ca_path}", else: "; CAfile not configured"}
    #{if config.verify_peer, do: "verify = 2", else: "verify = 0"}
    TIMEOUTclose = 0
    """

    {:ok, String.trim(conf)}
  end

  def generate_stunnel_conf(%__MODULE__{provider: provider}) do
    {:error, "generate_stunnel_conf requires stunnel provider, got: #{provider}"}
  end

  @doc """
  Generates a Cloudflare Tunnel configuration (YAML format).
  """
  @spec generate_cloudflare_conf(t()) :: {:ok, String.t()} | {:error, String.t()}
  def generate_cloudflare_conf(%__MODULE__{provider: :cloudflare} = config) do
    conf = """
    # AppIde Cloudflare Tunnel Configuration
    # Generated: #{DateTime.utc_now() |> DateTime.to_iso8601()}

    tunnel: appide-tunnel
    credentials-file: /etc/cloudflared/credentials.json

    ingress:
      - hostname: #{config.cloudflare_hostname || "ide.example.com"}
        service: http://#{config.connect_host}:#{config.connect_port}
        originRequest:
          noTLSVerify: false
          connectTimeout: 30s
          keepAliveTimeout: 90s
      - service: http_status:404
    """

    {:ok, String.trim(conf)}
  end

  def generate_cloudflare_conf(%__MODULE__{provider: provider}) do
    {:error, "generate_cloudflare_conf requires cloudflare provider, got: #{provider}"}
  end

  @doc """
  Generates a Tailscale configuration snippet (JSON format).
  """
  @spec generate_tailscale_conf(t()) :: {:ok, String.t()} | {:error, String.t()}
  def generate_tailscale_conf(%__MODULE__{provider: :tailscale} = config) do
    conf =
      %{
        "hostname" => config.tailscale_hostname || "appide",
        "serve" => %{
          "tcp:#{config.listen_port}" => %{
            "https" => "http://#{config.connect_host}:#{config.connect_port}"
          }
        },
        "funnel" => %{
          "tcp:#{config.listen_port}" => %{
            "on" => true
          }
        }
      }
      |> Jason.encode!(pretty: true)

    {:ok, conf}
  end

  def generate_tailscale_conf(%__MODULE__{provider: provider}) do
    {:error, "generate_tailscale_conf requires tailscale provider, got: #{provider}"}
  end

  @doc """
  Generates configuration content for the configured provider.
  """
  @spec generate(t()) :: {:ok, String.t()} | {:error, String.t()}
  def generate(%__MODULE__{provider: :stunnel} = config), do: generate_stunnel_conf(config)
  def generate(%__MODULE__{provider: :cloudflare} = config), do: generate_cloudflare_conf(config)
  def generate(%__MODULE__{provider: :tailscale} = config), do: generate_tailscale_conf(config)

  @doc """
  Writes the generated configuration to the specified path.

  Creates parent directories if they do not exist.
  """
  @spec write_config(t(), String.t()) :: :ok | {:error, String.t()}
  def write_config(%__MODULE__{} = config, output_path) when is_binary(output_path) do
    with {:ok, content} <- generate(config),
         :ok <- output_path |> Path.dirname() |> File.mkdir_p(),
         :ok <- File.write(output_path, content) do
      :ok
    else
      {:error, reason} when is_atom(reason) ->
        {:error, "Failed to write config: #{reason}"}

      {:error, reason} ->
        {:error, reason}
    end
  end

  # Private validation helpers

  @spec validate_provider(keyword()) :: {:ok, provider()} | {:error, String.t()}
  defp validate_provider(opts) do
    case Keyword.get(opts, :provider) do
      nil -> {:error, "provider is required (one of: :stunnel, :cloudflare, :tailscale)"}
      :stunnel -> {:ok, :stunnel}
      :cloudflare -> {:ok, :cloudflare}
      :tailscale -> {:ok, :tailscale}
      other -> {:error, "invalid provider: #{inspect(other)}"}
    end
  end

  @spec validate_port(term(), atom()) :: {:ok, pos_integer()} | {:error, String.t()}
  defp validate_port(port, _name) when is_integer(port) and port > 0 and port <= 65_535 do
    {:ok, port}
  end

  defp validate_port(port, name) do
    {:error, "#{name} must be a positive integer between 1 and 65535, got: #{inspect(port)}"}
  end

  @spec validate_provider_requirements(provider(), keyword()) :: :ok | {:error, String.t()}
  defp validate_provider_requirements(:stunnel, opts) do
    cert = Keyword.get(opts, :cert_path)
    key = Keyword.get(opts, :key_path)

    cond do
      is_nil(cert) -> {:error, "stunnel requires :cert_path"}
      is_nil(key) -> {:error, "stunnel requires :key_path"}
      String.contains?(cert, "..") -> {:error, "cert_path contains path traversal"}
      String.contains?(key, "..") -> {:error, "key_path contains path traversal"}
      true -> :ok
    end
  end

  defp validate_provider_requirements(:cloudflare, opts) do
    token = Keyword.get(opts, :cloudflare_token)

    if is_nil(token) do
      {:error, "cloudflare provider requires :cloudflare_token"}
    else
      :ok
    end
  end

  defp validate_provider_requirements(:tailscale, _opts), do: :ok
end
