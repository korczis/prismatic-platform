defmodule Prismatic.Logger do
  @moduledoc """
  Canonical Logger formatter for the entire Prismatic Platform umbrella.

  Lives in `prismatic_core` (zero in-umbrella deps, only `:jason` from
  hex) so every umbrella app — including narrowly-scoped test runs that
  do not start `:prismatic` — can rely on it being loaded. This was
  previously `Prismatic.Observability.Formatter` in `apps/prismatic`,
  but tests run from sibling apps would crash because the formatter
  module was not yet loaded when Logger handed it a record.

  ## Output modes

    * **Dev / test** — single-line, ANSI-colored, aligned metadata,
      grep-friendly. Optimized for human eyeballs in a terminal.
    * **Prod** — single-line JSON, ECS-compatible field naming,
      ingestion-ready (Loki / Grafana / ELK).

  Both modes share:

    * ISO8601 UTC timestamps with millisecond precision
      (`2026-05-07T01:42:13.482Z`).
    * Stable metadata flattening with secret redaction (see
      `redacted_keys/0`).
    * Bounded payloads — Logger truncates upstream; this formatter
      never adds unbounded inspect calls (see `safe_inspect/2`).
    * **Crash-safe** — any malformed message shape, unprintable
      metadata value, or formatter exception emits a structured
      `FORMATTER_FALLBACK` line instead of crashing the caller.

  ## Density modes (pretty mode only)

  Pretty output supports three density modes selected via
  `Application.put_env(:prismatic, :observability_density, mode)`:

    * `:compact` — second-precision timestamp, no subsystem brackets,
      MFA shown as last-2 module components without `:line`. Optimized
      for low-volume CLI scenarios.
    * `:normal` (default) — full ms-precision timestamp, subsystem
      brackets, MFA shown as last-2 module components + `:line`. The
      same line example from the original audit:

          2026-05-08T15:59:34.781Z INFO [prismatic.mcp] MCP.ParentWatchdog.start/0:61 pid=#PID<0.421.0> message...

    * `:verbose` — full module path + source file path + line + every
      configured metadata key. For deep debugging.

  JSON mode is unaffected by density — JSON always emits the full
  schema including module/function/arity/file/line.

  ## Wire-up

      # config/config.exs
      config :logger, :default_formatter,
        format: {Prismatic.Logger, :format},
        metadata: Prismatic.Logger.metadata_keys()

  ## Picking the JSON-vs-pretty mode

  The mode is chosen at *compile* time by inspecting `Mix.env/0`:
    * `:prod` → `:json`
    * everything else → `:pretty`

  Override at runtime via
  `Application.put_env(:prismatic, :observability_format, :json | :pretty)`
  before Logger initializes. The env namespace stays `:prismatic` for
  backward compatibility with existing operator runbooks.
  """

  @metadata_keys [
    :request_id,
    :trace_id,
    :span_id,
    :user_id,
    :session_id,
    :case_id,
    :entity_id,
    :tool,
    :app,
    :subsystem,
    :module,
    :function,
    :line,
    :file,
    :pid,
    :node,
    :registered_name,
    :initial_call,
    :crash_reason,
    :duration_ms,
    :transport,
    :view,
    :live_view,
    :websocket_state,
    :source,
    :correlation_id
  ]

  @redacted_keys [
    :password,
    :passwd,
    :secret,
    :api_key,
    :apikey,
    :authorization,
    :auth_token,
    :access_token,
    :refresh_token,
    :session_token,
    :cookie,
    :anthropic_api_key,
    :openai_api_key,
    :stripe_secret,
    :credit_card,
    :ssn
  ]

  @reset_ansi IO.ANSI.reset()
  @level_colors %{
    emergency: IO.ANSI.red() <> IO.ANSI.bright(),
    alert: IO.ANSI.red() <> IO.ANSI.bright(),
    critical: IO.ANSI.red() <> IO.ANSI.bright(),
    error: IO.ANSI.red(),
    warning: IO.ANSI.yellow(),
    warn: IO.ANSI.yellow(),
    notice: IO.ANSI.green(),
    info: IO.ANSI.cyan(),
    debug: IO.ANSI.faint()
  }
  @level_padded %{
    emergency: "EMERG",
    alert: "ALERT",
    critical: "CRIT ",
    error: "ERROR",
    warning: "WARN ",
    warn: "WARN ",
    notice: "NOTIC",
    info: "INFO ",
    debug: "DEBUG"
  }

  @compile_mode (case Mix.env() do
                   :prod -> :json
                   _ -> :pretty
                 end)

  @doc """
  Logger formatter callback. Wired up via
  `format: {Prismatic.Logger, :format}` in config.

  Crash-safe: any exception inside formatting paths is caught and a
  `FORMATTER_FALLBACK` line is emitted instead. The fallback line
  includes the original level, the rescued exception, the top
  stacktrace frame, and a bounded inspect of the original message —
  so debugging is still possible without crashing the caller.
  """
  @spec format(Logger.level(), iodata() | term(), Logger.Formatter.time(), keyword()) :: iodata()
  def format(level, message, timestamp, metadata) do
    safe_format(level, normalize_message(message), timestamp, metadata)
  rescue
    error ->
      fallback_iodata(level, message, timestamp, metadata, error, __STACKTRACE__)
  end

  @doc """
  Returns the compile-time mode (`:pretty` or `:json`). Exposed for
  tests and debug introspection.
  """
  @spec mode() :: :pretty | :json
  def mode, do: runtime_mode()

  @doc """
  Returns the current pretty-mode density (`:compact` | `:normal` | `:verbose`).

  Override via `Application.put_env(:prismatic, :observability_density, mode)`.
  Invalid values fall back to `:normal`.
  """
  @spec density() :: :compact | :normal | :verbose
  def density, do: runtime_density()

  @doc "Canonical metadata key list — feed this into every Logger backend."
  @spec metadata_keys() :: [atom()]
  def metadata_keys, do: @metadata_keys

  @doc "Atoms whose metadata value must be redacted in log output."
  @spec redacted_keys() :: [atom()]
  def redacted_keys, do: @redacted_keys

  @doc "Returns true if `key` is on the redacted list."
  @spec redact?(atom()) :: boolean()
  def redact?(key) when is_atom(key), do: key in @redacted_keys
  def redact?(_), do: false

  @doc """
  Bounded `inspect/2` for use in log messages and metadata values.

  Caps inspect output at 50 elements / 512 printable bytes (configurable)
  so callers cannot accidentally produce 50 KB log lines from large data
  structures. Use this **everywhere** you would otherwise interpolate
  `inspect(term)` into a Logger message.

  ## Examples

      iex> Prismatic.Logger.safe_inspect([1, 2, 3])
      "[1, 2, 3]"

      iex> Prismatic.Logger.safe_inspect(%{a: 1})
      "%{a: 1}"

      iex> Prismatic.Logger.safe_inspect(:hello, limit: 10)
      ":hello"
  """
  @spec safe_inspect(term(), keyword()) :: String.t()
  def safe_inspect(term, opts \\ []) do
    limit = Keyword.get(opts, :limit, 50)
    printable_limit = Keyword.get(opts, :printable_limit, 512)
    width = Keyword.get(opts, :width, 80)
    inspect(term, limit: limit, printable_limit: printable_limit, width: width, pretty: false)
  end

  # ---------------------------------------------------------------- safe paths

  defp safe_format(level, message, timestamp, metadata) do
    case runtime_mode() do
      :json -> format_json(level, message, timestamp, metadata)
      :pretty -> format_pretty(level, message, timestamp, metadata)
    end
  end

  defp runtime_mode do
    Application.get_env(:prismatic, :observability_format, @compile_mode)
  end

  defp runtime_density do
    case Application.get_env(:prismatic, :observability_density, :normal) do
      d when d in [:compact, :normal, :verbose] -> d
      _ -> :normal
    end
  end

  # ---------------------------------------------------------------- normalize

  # Crash-safe coercion of arbitrary Logger message shapes into a
  # plain string. Handles every shape Erlang/Elixir's `:logger` may
  # hand the formatter:
  #
  #   * Binary (UTF-8 string)        → returned as-is
  #   * Iolist                       → converted via `IO.chardata_to_string/1`
  #   * `{:string, content}` tuple   → unwraps and recurses (OTP 26+ shape)
  #   * `{:report, map | keyword}`   → bounded inspect of the report payload
  #   * Any other term               → bounded inspect via `safe_inspect/2`
  defp normalize_message(msg) when is_binary(msg), do: msg

  defp normalize_message(msg) when is_list(msg) do
    IO.chardata_to_string(msg)
  rescue
    _ -> safe_inspect(msg)
  end

  defp normalize_message({:string, content}) when is_binary(content) or is_list(content) do
    normalize_message(content)
  end

  defp normalize_message({:report, data}) when is_map(data), do: safe_inspect(data, limit: 100)
  defp normalize_message({:report, data}) when is_list(data), do: safe_inspect(data, limit: 100)

  defp normalize_message(msg), do: safe_inspect(msg)

  # ---------------------------------------------------------------- fallback

  defp fallback_iodata(level, message, timestamp, _metadata, error, stacktrace) do
    err_str = format_error_short(error)
    loc = top_frame(stacktrace)
    msg_str = safe_message_for_fallback(message)
    ts_str = safe_timestamp(timestamp)

    [
      "FORMATTER_FALLBACK ",
      err_str,
      " at=",
      loc,
      " level=",
      Atom.to_string(level),
      " ts=",
      ts_str,
      " msg=",
      safe_truncate(msg_str, 1024),
      ?\n
    ]
  end

  defp format_error_short(%{__exception__: true} = e), do: Exception.message(e)
  defp format_error_short(other), do: safe_inspect(other)

  defp top_frame([{mod, fun, arity, info} | _]) when is_atom(mod) and is_atom(fun) do
    file = info |> Keyword.get(:file, ~c"?") |> List.to_string()
    line = info |> Keyword.get(:line, 0) |> to_string()
    mod_str = mod |> Atom.to_string() |> strip_elixir_prefix()
    "#{mod_str}.#{fun}/#{arity} #{file}:#{line}"
  end

  defp top_frame(_), do: "?"

  defp safe_message_for_fallback(msg) do
    normalize_message(msg)
  rescue
    _ -> safe_inspect(msg)
  end

  defp safe_timestamp(ts) do
    iso8601_ms(ts)
  rescue
    _ -> "?"
  end

  # ---------------------------------------------------------------- pretty

  defp format_pretty(level, message, timestamp, metadata) do
    density = runtime_density()
    color = Map.get(@level_colors, level, "")
    label = Map.get(@level_padded, level, level |> Atom.to_string() |> String.upcase())
    msg_str = message |> normalize_message() |> single_line()

    [
      faint_color(),
      timestamp_for_density(timestamp, density),
      @reset_ansi,
      ?\s,
      color,
      label,
      @reset_ansi,
      ?\s,
      subsystem_for_density(metadata, density),
      mfa_iodata(metadata, density),
      msg_str,
      pretty_metadata(metadata, density),
      ?\n
    ]
  end

  defp faint_color, do: IO.ANSI.faint()

  defp timestamp_for_density(ts, :compact) do
    case iso8601_ms(ts) do
      <<date_time::binary-size(19), _rest::binary>> -> [date_time, "Z"]
      other -> other
    end
  end

  defp timestamp_for_density(ts, _), do: iso8601_ms(ts)

  defp subsystem_for_density(_metadata, :compact), do: ""
  defp subsystem_for_density(metadata, _), do: maybe_subsystem(metadata)

  defp maybe_subsystem(metadata) do
    case Keyword.get(metadata, :subsystem) || Keyword.get(metadata, :app) do
      nil ->
        ""

      mod when is_atom(mod) ->
        ["[", IO.ANSI.bright(), Atom.to_string(mod), @reset_ansi, "] "]

      bin when is_binary(bin) ->
        ["[", IO.ANSI.bright(), bin, @reset_ansi, "] "]

      _ ->
        ""
    end
  end

  # ---------------------------------------------------------------- MFA prominence

  defp mfa_iodata(metadata, density) do
    mod = Keyword.get(metadata, :module)
    fun = Keyword.get(metadata, :function)
    line = Keyword.get(metadata, :line)
    file = Keyword.get(metadata, :file)

    case format_mod(mod, density) do
      nil ->
        []

      "" ->
        []

      mod_str ->
        [
          IO.ANSI.faint(),
          combine_mfa(mod_str, fun),
          mfa_tail(line, file, density),
          @reset_ansi,
          ?\s
        ]
    end
  end

  defp format_mod(nil, _), do: nil

  defp format_mod(mod, :verbose) when is_atom(mod) do
    mod |> Atom.to_string() |> strip_elixir_prefix()
  end

  defp format_mod(mod, _) when is_atom(mod) do
    mod |> Atom.to_string() |> strip_elixir_prefix() |> last_two_components()
  end

  defp format_mod(mod, :verbose) when is_binary(mod), do: strip_elixir_prefix(mod)

  defp format_mod(mod, _) when is_binary(mod) do
    mod |> strip_elixir_prefix() |> last_two_components()
  end

  defp format_mod(_, _), do: nil

  defp last_two_components(str) when is_binary(str) do
    case String.split(str, ".") do
      [single] -> single
      parts -> parts |> Enum.take(-2) |> Enum.join(".")
    end
  end

  defp combine_mfa(mod_str, nil), do: mod_str
  defp combine_mfa(mod_str, fun) when is_binary(fun), do: [mod_str, ?., fun]
  defp combine_mfa(mod_str, fun) when is_atom(fun), do: [mod_str, ?., Atom.to_string(fun)]
  defp combine_mfa(mod_str, _), do: mod_str

  defp mfa_tail(_line, _file, :compact), do: []
  defp mfa_tail(line, _file, :normal) when is_integer(line), do: [?:, Integer.to_string(line)]
  defp mfa_tail(_line, _file, :normal), do: []

  defp mfa_tail(line, file, :verbose) when is_binary(file) and is_integer(line) do
    [?\s, file, ?:, Integer.to_string(line)]
  end

  defp mfa_tail(line, _file, :verbose) when is_integer(line), do: [?:, Integer.to_string(line)]
  defp mfa_tail(_, file, :verbose) when is_binary(file), do: [?\s, file]
  defp mfa_tail(_, _, :verbose), do: []

  # ---------------------------------------------------------------- metadata

  defp pretty_metadata(metadata, density) do
    keys = pretty_keys_for_density(density)
    pairs = for {k, v} <- metadata, k in keys, kv = pretty_pair(k, v), kv != nil, do: kv

    case pairs do
      [] -> ""
      [_ | _] -> [" ", IO.ANSI.faint(), Enum.intersperse(pairs, " "), @reset_ansi]
    end
  end

  defp pretty_keys_for_density(:compact), do: [:request_id, :duration_ms]

  defp pretty_keys_for_density(:verbose) do
    [
      :request_id,
      :trace_id,
      :span_id,
      :user_id,
      :session_id,
      :case_id,
      :entity_id,
      :duration_ms,
      :tool,
      :view,
      :pid,
      :node,
      :transport,
      :crash_reason,
      :correlation_id,
      :live_view
    ]
  end

  defp pretty_keys_for_density(_) do
    [
      :request_id,
      :trace_id,
      :user_id,
      :case_id,
      :entity_id,
      :duration_ms,
      :tool,
      :view
    ]
  end

  defp pretty_pair(_key, nil), do: nil
  defp pretty_pair(_key, ""), do: nil

  defp pretty_pair(:request_id, v),
    do: ["req=", short_id(v)]

  defp pretty_pair(:trace_id, v),
    do: ["trace=", short_id(v)]

  defp pretty_pair(:span_id, v),
    do: ["span=", short_id(v)]

  defp pretty_pair(:duration_ms, v) when is_number(v),
    do: ["dur=", to_string(round(v)), "ms"]

  defp pretty_pair(:pid, v) when is_pid(v),
    do: ["pid=", inspect(v)]

  defp pretty_pair(:pid, v) when is_binary(v),
    do: ["pid=", v]

  defp pretty_pair(:node, v) when is_atom(v),
    do: ["node=", Atom.to_string(v)]

  defp pretty_pair(:view, v) when is_atom(v),
    do: ["view=", v |> Atom.to_string() |> strip_elixir_prefix()]

  defp pretty_pair(:live_view, v) when is_atom(v),
    do: ["lv=", v |> Atom.to_string() |> strip_elixir_prefix()]

  defp pretty_pair(:crash_reason, v),
    do: ["crash=", v |> safe_inspect(limit: 20, printable_limit: 128)]

  defp pretty_pair(key, v) when is_atom(v),
    do: [Atom.to_string(key), "=", Atom.to_string(v)]

  defp pretty_pair(key, v) when is_binary(v) and byte_size(v) <= 64,
    do: [Atom.to_string(key), "=", v]

  defp pretty_pair(key, v) when is_binary(v),
    do: [Atom.to_string(key), "=", binary_part(v, 0, 60), "…"]

  defp pretty_pair(key, v) when is_integer(v) or is_float(v),
    do: [Atom.to_string(key), "=", to_string(v)]

  defp pretty_pair(_key, _v), do: nil

  defp short_id(v) when is_binary(v) and byte_size(v) > 8,
    do: binary_part(v, 0, 8) <> "…"

  defp short_id(v) when is_binary(v), do: v
  defp short_id(v), do: safe_inspect(v, limit: 5, printable_limit: 32)

  defp strip_elixir_prefix("Elixir." <> rest), do: rest
  defp strip_elixir_prefix(other), do: other

  defp single_line(str) when is_binary(str) do
    str
    |> String.replace(~r/\r?\n+/, " ⏎ ")
    |> String.replace(~r/[\t]+/, " ")
  end

  # ---------------------------------------------------------------- json

  defp format_json(level, message, timestamp, metadata) do
    payload = %{
      "@timestamp" => iso8601_ms(timestamp),
      "level" => Atom.to_string(level),
      "msg" => message |> normalize_message() |> safe_truncate(8 * 1024),
      "node" => Node.self() |> Atom.to_string()
    }

    payload = Map.merge(payload, encode_metadata(metadata))
    payload = Map.merge(payload, mfa_json_fields(metadata))

    case Jason.encode(payload) do
      {:ok, json} -> [json, ?\n]
      {:error, _} -> [Jason.encode!(safe_payload(level, message, timestamp)), ?\n]
    end
  end

  defp safe_payload(level, message, timestamp) do
    %{
      "@timestamp" => safe_timestamp(timestamp),
      "level" => Atom.to_string(level),
      "msg" => safe_message_for_fallback(message) |> safe_truncate(2 * 1024),
      "encode_error" => true
    }
  rescue
    _ ->
      %{
        "@timestamp" => DateTime.utc_now() |> DateTime.to_iso8601(),
        "level" => Atom.to_string(level),
        "msg" => "<unprintable>",
        "encode_error" => true
      }
  end

  # JSON-format MFA fields per mission spec. These replicate metadata
  # so log aggregators can index/group by `mfa` directly.
  defp mfa_json_fields(metadata) do
    mod = Keyword.get(metadata, :module)
    fun = Keyword.get(metadata, :function)

    case format_mod(mod, :verbose) do
      nil ->
        %{}

      mod_str ->
        {fun_name, arity} = split_function_arity(fun)

        base = %{
          "module" => mod_str,
          "mfa" => mfa_string(mod_str, fun_name, arity)
        }

        base
        |> maybe_put("function", fun_name)
        |> maybe_put("arity", arity)
    end
  end

  defp split_function_arity(nil), do: {nil, nil}

  defp split_function_arity(fun) when is_binary(fun) do
    case String.split(fun, "/", parts: 2) do
      [name, arity_str] ->
        case Integer.parse(arity_str) do
          {n, _} -> {name, n}
          :error -> {fun, nil}
        end

      [name] ->
        {name, nil}
    end
  end

  defp split_function_arity(fun) when is_atom(fun), do: {Atom.to_string(fun), nil}
  defp split_function_arity(_), do: {nil, nil}

  defp mfa_string(mod_str, nil, _arity), do: mod_str
  defp mfa_string(mod_str, fun_name, nil), do: "#{mod_str}.#{fun_name}"
  defp mfa_string(mod_str, fun_name, arity), do: "#{mod_str}.#{fun_name}/#{arity}"

  defp maybe_put(map, _key, nil), do: map
  defp maybe_put(map, key, value), do: Map.put(map, key, value)

  defp encode_metadata(metadata) do
    Enum.reduce(metadata, %{}, fn {k, v}, acc ->
      cond do
        k in @redacted_keys -> Map.put(acc, Atom.to_string(k), "[REDACTED]")
        k == :module -> acc
        k == :function -> acc
        true -> Map.put(acc, Atom.to_string(k), encode_value(v))
      end
    end)
  end

  defp encode_value(v) when is_binary(v), do: safe_truncate(v, 1024)
  defp encode_value(v) when is_integer(v) or is_float(v) or is_boolean(v) or is_nil(v), do: v
  defp encode_value(v) when is_atom(v), do: Atom.to_string(v)
  defp encode_value(v) when is_pid(v), do: inspect(v)
  defp encode_value(v) when is_reference(v), do: inspect(v)
  defp encode_value(v) when is_port(v), do: inspect(v)

  defp encode_value({mod, fun, arity})
       when is_atom(mod) and is_atom(fun) and is_integer(arity) do
    "#{strip_elixir_prefix(Atom.to_string(mod))}.#{fun}/#{arity}"
  end

  defp encode_value(v) when is_list(v) do
    if Keyword.keyword?(v) do
      bound_keyword(v)
    else
      bound_list(v)
    end
  end

  defp encode_value(v) when is_map(v) and not is_struct(v) do
    bound_map(v)
  end

  defp encode_value(v) when is_tuple(v) do
    v |> Tuple.to_list() |> bound_list()
  end

  defp encode_value(v) do
    v |> safe_inspect() |> safe_truncate(512)
  end

  # Per-collection size cap: keeps individual metadata values from blowing
  # up log lines when a caller hands the formatter a 10k-item list. Marks
  # truncated collections with a "__truncated__" sentinel so downstream
  # consumers can detect dropped data.
  @max_collection_size 100

  defp bound_list(list) do
    case Enum.split(list, @max_collection_size) do
      {head, []} ->
        Enum.map(head, &encode_value/1)

      {head, tail} ->
        Enum.map(head, &encode_value/1) ++
          ["...(truncated #{length(tail)} more)"]
    end
  end

  defp bound_keyword(list) do
    case Enum.split(list, @max_collection_size) do
      {head, []} ->
        Map.new(head, fn {k, val} -> {Atom.to_string(k), encode_value(val)} end)

      {head, tail} ->
        head
        |> Map.new(fn {k, val} -> {Atom.to_string(k), encode_value(val)} end)
        |> Map.put("__truncated__", "#{length(tail)} more")
    end
  end

  defp bound_map(m) do
    if map_size(m) > @max_collection_size do
      m
      |> Enum.take(@max_collection_size)
      |> Map.new(fn {k, val} -> {to_key(k), encode_value(val)} end)
      |> Map.put("__truncated__", "#{map_size(m) - @max_collection_size} more")
    else
      Map.new(m, fn {k, val} -> {to_key(k), encode_value(val)} end)
    end
  end

  defp to_key(k) when is_atom(k), do: Atom.to_string(k)
  defp to_key(k) when is_binary(k), do: k
  defp to_key(k), do: safe_inspect(k, limit: 5, printable_limit: 64)

  defp safe_truncate(str, max) when is_binary(str) do
    if byte_size(str) <= max do
      str
    else
      <<head::binary-size(max), _::binary>> = str
      head <> "…"
    end
  end

  defp safe_truncate(other, _max), do: other

  # ---------------------------------------------------------------- timestamps

  @spec iso8601_ms(Logger.Formatter.time() | NaiveDateTime.t() | DateTime.t()) :: String.t()
  defp iso8601_ms({{year, month, day}, {hour, minute, second, ms}}) do
    :io_lib.format(
      ~c"~4..0B-~2..0B-~2..0BT~2..0B:~2..0B:~2..0B.~3..0BZ",
      [year, month, day, hour, minute, second, ms]
    )
    |> IO.iodata_to_binary()
  end

  defp iso8601_ms({{year, month, day}, {hour, minute, second}}) do
    iso8601_ms({{year, month, day}, {hour, minute, second, 0}})
  end

  defp iso8601_ms(%NaiveDateTime{} = ndt) do
    ndt
    |> NaiveDateTime.to_erl()
    |> then(fn {date, {h, m, s}} ->
      ms = div(elem(ndt.microsecond, 0), 1000)
      iso8601_ms({date, {h, m, s, ms}})
    end)
  end

  defp iso8601_ms(%DateTime{} = dt) do
    dt
    |> DateTime.to_naive()
    |> iso8601_ms()
  end

  defp iso8601_ms(_other) do
    DateTime.utc_now() |> iso8601_ms()
  end
end
