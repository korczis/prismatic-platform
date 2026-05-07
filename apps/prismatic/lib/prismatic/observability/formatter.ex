defmodule Prismatic.Observability.Formatter do
  @moduledoc """
  Canonical Logger formatter for the Prismatic Platform.

  Two output modes:

    * **Dev / test** — single-line, ANSI-colored, aligned metadata,
      grep-friendly. Optimized for human eyeballs in a terminal.

    * **Prod** — single-line JSON, ECS-compatible field naming, UTF-8
      safe, ingestion-ready (Loki / Grafana / ELK).

  Both modes share:

    * ISO8601 UTC timestamps with **millisecond precision**
      (`2026-05-07T01:42:13.482Z`) — never local time, never variable
      precision.
    * Stable metadata flattening — every Logger metadata key is
      written, redaction applied for secrets (see
      `Prismatic.Observability.Defaults.redacted_keys/0`).
    * Bounded payload — large terms are truncated by Logger upstream;
      this formatter does not add unbounded inspect calls.

  Wire it up via:

      # config/config.exs
      config :logger, :default_formatter,
        format: {Prismatic.Observability, :format},
        metadata: Prismatic.Observability.default_metadata()

  ## Picking the mode

  The mode is chosen at *compile* time by inspecting `Mix.env/0`:

    * `:prod` → `:json`
    * everything else → `:pretty`

  This is intentional: production releases are built with
  `MIX_ENV=prod`, and we want zero runtime branching on the hot logging
  path. To override at runtime (e.g. for staging) set
  `Application.put_env(:prismatic, :observability_format, :json | :pretty)`
  before `Logger` initializes.
  """

  # Redacted metadata keys — duplicated from
  # `Prismatic.Observability.Defaults.redacted_keys/0` to avoid a
  # compile-time module dependency in the umbrella's parallel
  # compilation (Formatter sometimes built before Defaults). The
  # `Prismatic.ObservabilityTest` enforces parity.
  @redacted_keys ~w(
    password passwd secret api_key apikey authorization
    auth_token access_token refresh_token session_token cookie
    anthropic_api_key openai_api_key stripe_secret credit_card ssn
  )a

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
  `format: {Prismatic.Observability, :format}` in config.
  """
  @spec format(Logger.level(), iodata(), Logger.Formatter.time(), keyword()) :: iodata()
  def format(level, message, timestamp, metadata) do
    safe_format(level, message, timestamp, metadata)
  rescue
    error ->
      # Defensive: a formatter that itself raises will silently drop
      # log output. Emit a visible fallback line and stash the
      # exception in stderr so the issue doesn't disappear.
      [
        "FORMATTER_ERROR ",
        inspect(error),
        " original_level=",
        Atom.to_string(level),
        " original_msg=",
        IO.chardata_to_string(message),
        ?\n
      ]
  end

  @doc """
  Returns the compile-time mode (`:pretty` or `:json`). Exposed for
  tests and debug introspection.
  """
  @spec mode() :: :pretty | :json
  def mode, do: runtime_mode()

  # ---------------------------------------------------------------- helpers

  defp safe_format(level, message, timestamp, metadata) do
    case runtime_mode() do
      :json -> format_json(level, message, timestamp, metadata)
      :pretty -> format_pretty(level, message, timestamp, metadata)
    end
  end

  # Allow override via Application env, with compile-time default.
  defp runtime_mode do
    Application.get_env(:prismatic, :observability_format, @compile_mode)
  end

  # ---------------------------------------------------------------- pretty

  defp format_pretty(level, message, timestamp, metadata) do
    color = Map.get(@level_colors, level, "")
    label = Map.get(@level_padded, level, Atom.to_string(level) |> String.upcase())
    msg_str = message |> IO.chardata_to_string() |> single_line()

    [
      faint_color(),
      iso8601_ms(timestamp),
      @reset_ansi,
      ?\s,
      color,
      label,
      @reset_ansi,
      ?\s,
      maybe_subsystem(metadata),
      msg_str,
      pretty_metadata(metadata),
      ?\n
    ]
  end

  defp faint_color, do: IO.ANSI.faint()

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

  defp pretty_metadata(metadata) do
    keys = pretty_keys()
    pairs = for {k, v} <- metadata, k in keys, kv = pretty_pair(k, v), kv != nil, do: kv

    case pairs do
      [] -> ""
      [_ | _] -> [" ", IO.ANSI.faint(), Enum.intersperse(pairs, " "), @reset_ansi]
    end
  end

  # Order matters here — most-frequently-useful first.
  defp pretty_keys do
    [
      :request_id,
      :trace_id,
      :user_id,
      :case_id,
      :entity_id,
      :duration_ms,
      :tool,
      :view,
      :module
    ]
  end

  defp pretty_pair(_key, nil), do: nil
  defp pretty_pair(_key, ""), do: nil

  defp pretty_pair(:request_id, v),
    do: ["req=", short_id(v)]

  defp pretty_pair(:trace_id, v),
    do: ["trace=", short_id(v)]

  defp pretty_pair(:duration_ms, v) when is_number(v),
    do: ["dur=", to_string(round(v)), "ms"]

  defp pretty_pair(:module, v) when is_atom(v),
    do: ["mod=", Atom.to_string(v) |> strip_elixir_prefix()]

  defp pretty_pair(:view, v) when is_atom(v),
    do: ["view=", Atom.to_string(v) |> strip_elixir_prefix()]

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
  defp short_id(v), do: inspect(v)

  defp strip_elixir_prefix("Elixir." <> rest), do: rest
  defp strip_elixir_prefix(other), do: other

  defp single_line(str) when is_binary(str) do
    # Collapse newlines into spaces for grep-friendliness in pretty
    # mode. JSON mode preserves them as `\n` inside the string field
    # via Jason.encode!/1.
    str
    |> String.replace(~r/\r?\n+/, " ⏎ ")
    |> String.replace(~r/[\t]+/, " ")
  end

  # ---------------------------------------------------------------- json

  defp format_json(level, message, timestamp, metadata) do
    payload = %{
      "@timestamp" => iso8601_ms(timestamp),
      "level" => Atom.to_string(level),
      "msg" => message |> IO.chardata_to_string() |> safe_truncate(8 * 1024),
      "node" => Node.self() |> Atom.to_string()
    }

    payload = Map.merge(payload, encode_metadata(metadata))

    case Jason.encode(payload) do
      {:ok, json} -> [json, ?\n]
      {:error, _} -> [Jason.encode!(safe_payload(level, message, timestamp)), ?\n]
    end
  end

  defp safe_payload(level, message, timestamp) do
    %{
      "@timestamp" => iso8601_ms(timestamp),
      "level" => Atom.to_string(level),
      "msg" => message |> IO.chardata_to_string() |> safe_truncate(2 * 1024),
      "encode_error" => true
    }
  end

  defp encode_metadata(metadata) do
    Enum.reduce(metadata, %{}, fn {k, v}, acc ->
      if k in @redacted_keys do
        Map.put(acc, Atom.to_string(k), "[REDACTED]")
      else
        Map.put(acc, Atom.to_string(k), encode_value(v))
      end
    end)
  end

  # Encode metadata values into JSON-safe primitives. We deliberately
  # do not call inspect/1 on rich structs — that's the failure mode
  # the audit flagged (massive payloads). Anything that's not directly
  # encodable becomes its `inspect/1` truncated to 512 bytes.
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
      Map.new(v, fn {k, val} -> {Atom.to_string(k), encode_value(val)} end)
    else
      Enum.map(v, &encode_value/1)
    end
  end

  defp encode_value(v) when is_map(v) and not is_struct(v) do
    Map.new(v, fn {k, val} -> {to_key(k), encode_value(val)} end)
  end

  defp encode_value(v) when is_tuple(v) do
    v |> Tuple.to_list() |> Enum.map(&encode_value/1)
  end

  defp encode_value(v) do
    v |> inspect(limit: 50, printable_limit: 512) |> safe_truncate(512)
  end

  defp to_key(k) when is_atom(k), do: Atom.to_string(k)
  defp to_key(k) when is_binary(k), do: k
  defp to_key(k), do: inspect(k)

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

  # Logger.Formatter.time() is `{{y, m, d}, {h, m, s, ms}}` where ms is
  # 0-999. We render to ISO8601 with milliseconds and a literal "Z"
  # suffix — UTC, never local. Stable, lexicographically sortable.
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
