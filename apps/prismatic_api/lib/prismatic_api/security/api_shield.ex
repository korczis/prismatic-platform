defmodule PrismaticApi.Security.APIShield do
  @moduledoc """
  WAF-like protection layer for the Prismatic API.

  Provides defense against common web attacks including SQL injection,
  XSS, command injection, and other OWASP Top 10 vulnerabilities.

  ## Features

  - **SQL Injection Detection**: Pattern-based detection of SQL injection attempts
  - **XSS Prevention**: Sanitization and detection of cross-site scripting
  - **Command Injection**: Detection of shell command injection attempts
  - **Path Traversal**: Prevention of directory traversal attacks
  - **Rate Limiting Integration**: Automatic blocking of abusive clients
  - **Request Size Limits**: Configurable payload size limits
  - **IP Blocking**: Automatic and manual IP blocklisting

  ## Detection Modes

  - `:detect` - Log threats but allow requests (monitoring mode)
  - `:block` - Block detected threats and return 403
  - `:strict` - Block and add IP to temporary blocklist
  """

  use GenServer

  require Logger

  @type threat_type ::
          :sql_injection
          | :xss
          | :command_injection
          | :path_traversal
          | :header_injection
          | :ldap_injection
          | :xml_injection
          | :request_smuggling
          | :oversized_request
          | :rate_limit_exceeded
          | :blocked_ip

  @type detection_result :: :safe | {:threat, threat_type(), String.t()}
  @type mode :: :detect | :block | :strict

  @type shield_config :: %{
          mode: mode(),
          max_request_size: pos_integer(),
          max_parameter_length: pos_integer(),
          blocked_ips: MapSet.t(),
          whitelist_ips: MapSet.t(),
          custom_rules: [custom_rule()]
        }

  @type custom_rule :: {atom(), Regex.t() | (String.t() -> boolean())}

  # SQL injection patterns
  @sql_patterns [
    ~r/(\%27)|(\')|(\-\-)|(\%23)|(#)/i,
    ~r/((\%3D)|(=))[^\n]*((\%27)|(\')|(\-\-)|(\%3B)|(;))/i,
    ~r/\w*((\%27)|(\'))((\%6F)|o|(\%4F))((\%72)|r|(\%52))/i,
    ~r/((\%27)|(\'))union/i,
    ~r/exec(\s|\+)+(s|x)p\w+/i,
    ~r/UNION(\s+)ALL(\s+)SELECT/i,
    ~r/SELECT(\s+).+(\s+)FROM/i,
    ~r/INSERT(\s+)INTO/i,
    ~r/DELETE(\s+)FROM/i,
    ~r/DROP(\s+)(TABLE|DATABASE)/i,
    ~r/TRUNCATE(\s+)TABLE/i,
    ~r/UPDATE(\s+)\w+(\s+)SET/i,
    ~r/\bOR\b.+\b=\b/i,
    ~r/\bAND\b.+\b=\b/i,
    ~r/1\s*=\s*1/,
    ~r/\'.*\bOR\b.*\'/i,
    ~r/SLEEP\s*\(/i,
    ~r/BENCHMARK\s*\(/i,
    ~r/WAITFOR\s+DELAY/i
  ]

  # XSS patterns
  @xss_patterns [
    ~r{<script[^>]*>.*?</script>}is,
    ~r/<script[^>]*>/i,
    ~r/javascript:/i,
    ~r/vbscript:/i,
    ~r/on\w+\s*=/i,
    ~r/<iframe[^>]*>/i,
    ~r/<object[^>]*>/i,
    ~r/<embed[^>]*>/i,
    ~r/<link[^>]*>/i,
    ~r{<style[^>]*>.*?</style>}is,
    ~r/expression\s*\(/i,
    ~r/url\s*\(/i,
    ~r/<!--/,
    ~r/-->/,
    ~r/<!\[CDATA\[/i,
    ~r/\]\]>/
  ]

  # Command injection patterns
  @command_patterns [
    ~r/[;&|`$]|\$\(/,
    ~r/\|\|/,
    ~r/&&/,
    ~r{>\s*/dev/null},
    ~r{\bcat\b.*/}i,
    ~r/\bls\b.*-/i,
    ~r/\bwhoami\b/i,
    ~r/\buname\b/i,
    ~r/\bpasswd\b/i,
    ~r/\bshadow\b/i,
    ~r/\beval\b\s*\(/i,
    ~r/\bexec\b\s*\(/i,
    ~r/\bsystem\b\s*\(/i,
    ~r{/etc/passwd},
    ~r{/etc/shadow},
    ~r/\bbase64\b/i,
    ~r/\bcurl\b.*http/i,
    ~r/\bwget\b.*http/i
  ]

  # Path traversal patterns
  @path_traversal_patterns [
    ~r{\.\.[/\\]},
    ~r/\.\.%2[fF]/,
    ~r{%2e%2e[/\\%]}i,
    ~r/\.\.%5[cC]/,
    ~r/\.\.\\/,
    ~r{/\.\.$},
    ~r{file://}i,
    ~r{/etc/},
    ~r{/proc/},
    ~r{/var/log/},
    ~r/C:\\Windows/i,
    ~r/C:\\Users/i
  ]

  # Header injection patterns
  @header_injection_patterns [
    ~r/[\r\n]/,
    ~r/%0[aAdD]/,
    ~r/Set-Cookie:/i,
    ~r{HTTP/\d}i
  ]

  # ETS tables
  @blocked_ips_table :api_shield_blocked_ips
  @threat_log_table :api_shield_threat_log

  # Client API

  @doc """
  Starts the API Shield.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, {:server, opts}, name: __MODULE__)
  end

  @doc """
  Analyzes a request for security threats.
  """
  @spec analyze_request(Plug.Conn.t()) :: detection_result()
  def analyze_request(conn) do
    ip = get_client_ip(conn)

    with :safe <- check_blocked_ip(ip),
         :safe <- check_request_size(conn),
         :safe <- analyze_path(conn.request_path),
         :safe <- analyze_query_params(conn.query_params),
         :safe <- analyze_body_params(conn.body_params),
         :safe <- analyze_headers(conn.req_headers) do
      :safe
    end
  end

  @doc """
  Plug initialization.
  """
  def init(opts) when is_list(opts), do: opts

  @impl true
  def init({:server, opts}) do
    # Create ETS tables
    :ets.new(@blocked_ips_table, [:set, :named_table, :public])
    :ets.new(@threat_log_table, [:set, :named_table, :public])

    config = %{
      mode: Keyword.get(opts, :mode, :block),
      max_request_size: Keyword.get(opts, :max_request_size, 10_000_000),
      max_parameter_length: Keyword.get(opts, :max_parameter_length, 10_000),
      blocked_ips: MapSet.new(Keyword.get(opts, :blocked_ips, [])),
      whitelist_ips: MapSet.new(Keyword.get(opts, :whitelist_ips, ["127.0.0.1"])),
      custom_rules: Keyword.get(opts, :custom_rules, [])
    }

    # Schedule cleanup
    schedule_cleanup()

    {:ok, config}
  end

  @doc """
  Plug call function for integration with Phoenix router.
  """
  def call(conn, _opts) do
    protect(conn)
  end

  @doc """
  Plug for protecting routes.

  Health-check paths (`/api/v1/health*`) bypass the 95-regex analysis entirely
  — they're monitoring probes, not user requests, and the perf budget is
  10ms (per `mix performance.check`). Bypassing here keeps the health
  endpoint at ~5ms instead of ~180ms.
  """
  @spec protect(Plug.Conn.t(), keyword()) :: Plug.Conn.t()
  def protect(conn, _opts \\ []) do
    if health_check_path?(conn.request_path) do
      conn
    else
      do_protect(conn)
    end
  end

  # Pattern match (not String.starts_with?) so /api/v1/healthcare and
  # /api/v1/health_admin do NOT silently inherit the bypass. Only the
  # exact /api/v1/health endpoint and its true sub-paths bypass.
  defp health_check_path?("/api/v1/health"), do: true
  defp health_check_path?("/api/v1/health/" <> _), do: true
  defp health_check_path?(_), do: false

  defp do_protect(conn) do
    case analyze_request(conn) do
      :safe ->
        conn

      {:threat, type, detail} ->
        config = get_config()
        log_threat(conn, type, detail)

        case config.mode do
          :detect ->
            conn

          :block ->
            conn
            |> Plug.Conn.put_status(403)
            |> Phoenix.Controller.json(%{
              ok: false,
              error: "Request blocked by security shield",
              code: "SECURITY_THREAT_DETECTED"
            })
            |> Plug.Conn.halt()

          :strict ->
            block_ip(get_client_ip(conn), 3600)

            conn
            |> Plug.Conn.put_status(403)
            |> Phoenix.Controller.json(%{
              ok: false,
              error: "Request blocked by security shield",
              code: "SECURITY_THREAT_DETECTED"
            })
            |> Plug.Conn.halt()
        end
    end
  end

  @doc """
  Blocks an IP address.
  """
  @spec block_ip(String.t(), pos_integer()) :: :ok
  def block_ip(ip, duration_seconds \\ 3600) do
    expires_at = System.system_time(:second) + duration_seconds
    :ets.insert(@blocked_ips_table, {ip, expires_at})
    Logger.warning("API Shield: Blocked IP #{ip} for #{duration_seconds} seconds")
    :ok
  rescue
    _e in ArgumentError -> :ok
  end

  @doc """
  Unblocks an IP address.
  """
  @spec unblock_ip(String.t()) :: :ok
  def unblock_ip(ip) do
    :ets.delete(@blocked_ips_table, ip)
    :ok
  rescue
    _e in ArgumentError -> :ok
  end

  @doc """
  Checks if an IP is blocked.
  """
  @spec ip_blocked?(String.t()) :: boolean()
  def ip_blocked?(ip) do
    case :ets.lookup(@blocked_ips_table, ip) do
      [{^ip, expires_at}] ->
        if expires_at > System.system_time(:second) do
          true
        else
          :ets.delete(@blocked_ips_table, ip)
          false
        end

      [] ->
        false
    end
  rescue
    _e in ArgumentError -> false
  end

  @doc """
  Returns current shield configuration.
  """
  @spec get_config() :: shield_config()
  def get_config do
    GenServer.call(__MODULE__, :get_config, 15_000)
  end

  @doc """
  Updates shield configuration.
  """
  @spec update_config(map()) :: :ok
  def update_config(updates) do
    GenServer.call(__MODULE__, {:update_config, updates}, 15_000)
  end

  @doc """
  Returns recent threat log entries.
  """
  @spec threat_log(pos_integer()) :: [map()]
  def threat_log(limit \\ 100) do
    :ets.tab2list(@threat_log_table)
    |> Enum.sort_by(fn {_, entry} -> entry.timestamp end, :desc)
    |> Enum.take(limit)
    |> Enum.map(fn {_, entry} -> entry end)
  rescue
    _e in ArgumentError -> []
  end

  @doc """
  Sanitizes a string by removing potentially dangerous content.
  """
  @spec sanitize(String.t()) :: String.t()
  def sanitize(input) when is_binary(input) do
    input
    |> String.replace(~r/<[^>]*>/, "")
    |> String.replace(~r/javascript:/i, "")
    |> String.replace(~r/on\w+=/i, "")
    |> PrismaticApi.Security.HtmlEncoder.encode()
  rescue
    _e in [ArgumentError, RuntimeError] -> ""
  end

  def sanitize(input), do: input

  # Server Callbacks

  @impl true
  def handle_call(:get_config, _from, config) do
    {:reply, config, config}
  end

  @impl true
  def handle_call({:update_config, updates}, _from, config) do
    new_config = Map.merge(config, updates)
    {:reply, :ok, new_config}
  end

  @impl true
  def handle_info(:cleanup, config) do
    cleanup_expired_blocks()
    cleanup_old_logs()
    schedule_cleanup()
    {:noreply, config}
  end

  # Private Functions - Analysis

  defp check_blocked_ip(ip) do
    if ip_blocked?(ip) do
      {:threat, :blocked_ip, "IP address is blocked"}
    else
      :safe
    end
  end

  defp check_request_size(conn) do
    config = get_config()

    content_length =
      case Plug.Conn.get_req_header(conn, "content-length") do
        [length] -> String.to_integer(length)
        _ -> 0
      end

    if content_length > config.max_request_size do
      {:threat, :oversized_request, "Request exceeds maximum size"}
    else
      :safe
    end
  rescue
    _e in [ArgumentError, RuntimeError] -> :safe
  end

  defp analyze_path(path) do
    analyze_string(path, :path_traversal, @path_traversal_patterns)
  end

  defp analyze_query_params(params) when is_map(params) do
    params
    |> Enum.reduce_while(:safe, fn {_key, value}, _acc ->
      case analyze_value(value) do
        :safe -> {:cont, :safe}
        threat -> {:halt, threat}
      end
    end)
  end

  defp analyze_query_params(_), do: :safe

  defp analyze_body_params(params) when is_map(params) do
    params
    |> Enum.reduce_while(:safe, fn {_key, value}, _acc ->
      case analyze_value(value) do
        :safe -> {:cont, :safe}
        threat -> {:halt, threat}
      end
    end)
  end

  defp analyze_body_params(_), do: :safe

  defp analyze_headers(headers) do
    headers
    |> Enum.reduce_while(:safe, fn {_name, value}, _acc ->
      case analyze_string(value, :header_injection, @header_injection_patterns) do
        :safe -> {:cont, :safe}
        threat -> {:halt, threat}
      end
    end)
  end

  defp analyze_value(value) when is_binary(value) do
    with :safe <- analyze_string(value, :sql_injection, @sql_patterns),
         :safe <- analyze_string(value, :xss, @xss_patterns),
         :safe <- analyze_string(value, :command_injection, @command_patterns),
         :safe <- analyze_string(value, :path_traversal, @path_traversal_patterns) do
      :safe
    end
  end

  defp analyze_value(value) when is_map(value) do
    analyze_body_params(value)
  end

  defp analyze_value(value) when is_list(value) do
    Enum.reduce_while(value, :safe, fn item, _acc ->
      case analyze_value(item) do
        :safe -> {:cont, :safe}
        threat -> {:halt, threat}
      end
    end)
  end

  defp analyze_value(_), do: :safe

  defp analyze_string(string, threat_type, patterns) when is_binary(string) do
    Enum.reduce_while(patterns, :safe, fn pattern, _acc ->
      if Regex.match?(pattern, string) do
        {:halt, {:threat, threat_type, "Pattern match: #{inspect(pattern.source)}"}}
      else
        {:cont, :safe}
      end
    end)
  end

  defp analyze_string(_, _, _), do: :safe

  # Private Functions - Logging

  defp log_threat(conn, type, detail) do
    ip = get_client_ip(conn)

    entry = %{
      id: generate_id(),
      timestamp: DateTime.utc_now(),
      ip: ip,
      threat_type: type,
      detail: detail,
      path: conn.request_path,
      method: conn.method,
      user_agent: get_user_agent(conn)
    }

    :ets.insert(@threat_log_table, {entry.id, entry})

    Logger.warning(
      "API Shield: Detected #{type} threat from #{ip} - #{detail} - Path: #{conn.request_path}"
    )

    # Emit telemetry
    :telemetry.execute(
      [:prismatic_api, :security, :threat_detected],
      %{count: 1},
      %{type: type, ip: ip, path: conn.request_path}
    )
  end

  # Private Functions - Helpers

  defp get_client_ip(conn) do
    case Plug.Conn.get_req_header(conn, "x-forwarded-for") do
      [ip | _] -> ip |> String.split(",") |> List.first() |> String.trim()
      [] -> conn.remote_ip |> :inet.ntoa() |> to_string()
    end
  rescue
    _e in [ArgumentError, RuntimeError, FunctionClauseError] -> "unknown"
  end

  defp get_user_agent(conn) do
    case Plug.Conn.get_req_header(conn, "user-agent") do
      [ua | _] -> ua
      [] -> "unknown"
    end
  end

  defp generate_id do
    :crypto.strong_rand_bytes(8)
    |> Base.url_encode64(padding: false)
  end

  # Private Functions - Cleanup

  defp schedule_cleanup do
    Process.send_after(self(), :cleanup, 60_000)
  end

  defp cleanup_expired_blocks do
    now = System.system_time(:second)

    :ets.foldl(
      fn {ip, expires_at}, _acc ->
        if expires_at < now do
          :ets.delete(@blocked_ips_table, ip)
        end

        nil
      end,
      nil,
      @blocked_ips_table
    )
  rescue
    _e in ArgumentError -> :ok
  end

  defp cleanup_old_logs do
    cutoff = DateTime.add(DateTime.utc_now(), -86_400, :second)

    :ets.foldl(
      fn {id, entry}, _acc ->
        if DateTime.compare(entry.timestamp, cutoff) == :lt do
          :ets.delete(@threat_log_table, id)
        end

        nil
      end,
      nil,
      @threat_log_table
    )
  rescue
    _e in ArgumentError -> :ok
  end
end

# Simple HTML entities encoder for XSS prevention
defmodule PrismaticApi.Security.HtmlEncoder do
  @moduledoc """
  Simple HTML entity encoder for XSS prevention.

  Encodes dangerous HTML characters to their entity equivalents.
  """

  @doc """
  Encodes HTML special characters to prevent XSS attacks.

  ## Examples

      iex> PrismaticApi.Security.HtmlEncoder.encode("<script>alert('xss')</script>")
      "&lt;script&gt;alert(&#39;xss&#39;)&lt;/script&gt;"
  """
  @spec encode(String.t()) :: String.t()
  def encode(string) when is_binary(string) do
    string
    |> String.replace("&", "&amp;")
    |> String.replace("<", "&lt;")
    |> String.replace(">", "&gt;")
    |> String.replace("\"", "&quot;")
    |> String.replace("'", "&#39;")
  end
end
