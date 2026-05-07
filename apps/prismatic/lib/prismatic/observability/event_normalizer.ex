defmodule Prismatic.Observability.EventNormalizer do
  @moduledoc """
  Normalize a raw `:logger`-handler event (or an internal telemetry
  envelope) into a `%Prismatic.Observability.LogEvent{}`.

  The normalizer is the **single point** where:

    * Logger metadata gets translated to LogEvent fields
    * Redaction is applied
    * Fingerprint is computed
    * Severity scoring runs
    * Autoheal candidate detection runs (light-weight)

  Heavy autoheal logic lives in `Prismatic.Observability.AutohealBridge`;
  this module just sets `autoheal_candidate: true` for events that
  obviously qualify (level >= warning + recurring fingerprint will be
  decided by the bridge after persist).
  """

  alias Prismatic.Observability.Fingerprint
  alias Prismatic.Observability.LogEvent
  alias Prismatic.Observability.Redactor

  # Severity scoring table. 0-100. Higher = more attention needed.
  @level_severity %{
    debug: 5,
    info: 15,
    notice: 25,
    warning: 50,
    error: 75,
    critical: 90,
    alert: 95,
    emergency: 100
  }

  @autoheal_minimum_level :warning

  @doc """
  Normalize a `:logger` event tuple `{level, msg, timestamp, metadata}`
  into a `%LogEvent{}`.

  `timestamp` is `Logger.Formatter.time()`
  (`{{y,m,d}, {h,m,s,ms}}`). The output uses
  `DateTime.t/0` (UTC, microsecond precision).
  """
  @spec normalize(atom(), iodata(), term(), keyword()) :: LogEvent.t()
  def normalize(level, msg, timestamp, metadata)
      when is_atom(level) and is_list(metadata) do
    redacted = Redactor.redact(metadata)
    msg_str = msg |> IO.chardata_to_string() |> truncate(8 * 1024)

    {kind, event_type} = derive_kind_and_event_type(level, redacted)
    base_fields = base_fields_from_metadata(redacted)

    fingerprint =
      Fingerprint.compute(%{
        kind: kind,
        module: base_fields.module,
        event_type: event_type,
        level: level,
        message: msg_str
      })

    severity = severity_score(level, fingerprint, redacted)
    autoheal? = autoheal_candidate?(level, severity, redacted)

    %LogEvent{
      id: nil,
      timestamp: to_datetime(timestamp),
      level: level,
      message: msg_str,
      event_type: event_type,
      kind: Atom.to_string(kind),
      source: source_label(),
      app: base_fields.app,
      subsystem: base_fields.subsystem,
      domain: base_fields.domain,
      module: base_fields.module,
      function: base_fields.function,
      line: base_fields.line,
      node: Atom.to_string(Node.self()),
      hostname: hostname(),
      pid: base_fields.pid,
      process_label: base_fields.process_label,
      request_id: stringify(base_fields.request_id),
      trace_id: stringify(base_fields.trace_id),
      span_id: stringify(base_fields.span_id),
      session_id: stringify(base_fields.session_id),
      user_id: stringify(base_fields.user_id),
      case_id: stringify(base_fields.case_id),
      entity_id: stringify(base_fields.entity_id),
      liveview: base_fields.liveview,
      route: base_fields.route,
      method: base_fields.method,
      status: base_fields.status,
      duration_ms: base_fields.duration_ms,
      metadata: extra_metadata(redacted),
      tags: tags_from_metadata(redacted),
      fingerprint: fingerprint,
      severity_score: severity,
      autoheal_candidate: autoheal?,
      autoheal_status: nil
    }
  end

  # ---- private

  defp base_fields_from_metadata(metadata) do
    md = Map.new(metadata)

    %{
      app: stringify(Map.get(md, :app)),
      subsystem: stringify(Map.get(md, :subsystem)),
      domain: stringify(Map.get(md, :domain)),
      module: module_string(Map.get(md, :module)),
      function: function_string(Map.get(md, :function)),
      line: integer_or_nil(Map.get(md, :line)),
      pid: pid_string(Map.get(md, :pid)),
      process_label:
        stringify(Map.get(md, :process_label)) || stringify(Map.get(md, :registered_name)),
      request_id: Map.get(md, :request_id),
      trace_id: Map.get(md, :trace_id) || Map.get(md, :correlation_id),
      span_id: Map.get(md, :span_id),
      session_id: Map.get(md, :session_id),
      user_id: Map.get(md, :user_id),
      case_id: Map.get(md, :case_id),
      entity_id: Map.get(md, :entity_id),
      liveview: stringify(Map.get(md, :live_view) || Map.get(md, :view)),
      route: stringify(Map.get(md, :route)),
      method: stringify(Map.get(md, :method)),
      status: integer_or_nil(Map.get(md, :status)),
      duration_ms: integer_or_nil(Map.get(md, :duration_ms))
    }
  end

  defp derive_kind_and_event_type(level, metadata) do
    md = Map.new(metadata)

    cond do
      Map.get(md, :crash_reason) ->
        {:crash, Map.get(md, :event_type, "process.crash")}

      Map.get(md, :phase) ->
        {:startup, "bootstrap." <> stringify(Map.get(md, :phase))}

      Map.get(md, :event_type) ->
        kind = if level in [:error, :critical, :alert, :emergency], do: :log, else: :log
        {kind, stringify(Map.get(md, :event_type))}

      true ->
        {:log, nil}
    end
  end

  defp severity_score(level, fingerprint, metadata) do
    base = Map.get(@level_severity, level, 50)
    md = Map.new(metadata)

    bonus =
      cond do
        Map.get(md, :crash_reason) -> 10
        Map.get(md, :autoheal_candidate) == true -> 5
        true -> 0
      end

    # Future: cluster lookup by fingerprint to bump severity for
    # already-known recurring patterns. Done in AutohealBridge.
    _ = fingerprint
    min(base + bonus, 100)
  end

  defp autoheal_candidate?(level, severity, metadata) do
    md = Map.new(metadata)

    cond do
      Map.get(md, :autoheal_candidate) == true -> true
      Map.get(md, :crash_reason) -> true
      level_at_least?(level, @autoheal_minimum_level) and severity >= 60 -> true
      true -> false
    end
  end

  defp level_at_least?(actual, minimum) do
    Map.get(@level_severity, actual, 0) >= Map.get(@level_severity, minimum, 50)
  end

  # Metadata that wasn't promoted to a top-level field gets stuffed
  # into the metadata map. We strip the canonical keys to avoid
  # duplication, redact again defensively, and bound size.
  defp extra_metadata(metadata) do
    promoted = ~w(
      app subsystem domain module function line pid process_label
      registered_name request_id trace_id span_id session_id user_id
      case_id entity_id live_view view route method status duration_ms
      crash_reason event_type tags correlation_id
    )a

    metadata
    |> Enum.reject(fn {k, _v} -> k in promoted end)
    |> Enum.take(50)
    |> Map.new(fn {k, v} -> {Atom.to_string(k), encode_value(v)} end)
  end

  defp tags_from_metadata(metadata) do
    metadata
    |> Map.new()
    |> Map.get(:tags, [])
    |> List.wrap()
    |> Enum.map(&stringify/1)
    |> Enum.reject(&is_nil/1)
  end

  defp module_string(nil), do: nil
  defp module_string(m) when is_atom(m), do: m |> Atom.to_string() |> strip_elixir_prefix()
  defp module_string(m) when is_binary(m), do: m
  defp module_string(_), do: nil

  defp function_string(nil), do: nil

  defp function_string({fun, arity}) when is_atom(fun) and is_integer(arity),
    do: "#{fun}/#{arity}"

  defp function_string(f) when is_atom(f), do: Atom.to_string(f)
  defp function_string(f) when is_binary(f), do: f
  defp function_string(_), do: nil

  defp pid_string(nil), do: nil
  defp pid_string(p) when is_pid(p), do: inspect(p)
  defp pid_string(p) when is_binary(p), do: p
  defp pid_string(_), do: nil

  defp integer_or_nil(nil), do: nil
  defp integer_or_nil(n) when is_integer(n), do: n
  defp integer_or_nil(n) when is_float(n), do: round(n)
  defp integer_or_nil(_), do: nil

  defp stringify(nil), do: nil
  defp stringify(v) when is_binary(v), do: v
  defp stringify(v) when is_atom(v), do: Atom.to_string(v)
  defp stringify(v) when is_integer(v) or is_float(v), do: to_string(v)
  defp stringify(v), do: inspect(v, limit: 5)

  defp encode_value(v) when is_binary(v) and byte_size(v) <= 1024, do: v
  defp encode_value(v) when is_binary(v), do: binary_part(v, 0, 1024) <> "…"
  defp encode_value(v) when is_integer(v) or is_float(v) or is_boolean(v) or is_nil(v), do: v
  defp encode_value(v) when is_atom(v), do: Atom.to_string(v)
  defp encode_value(v) when is_pid(v), do: inspect(v)

  defp encode_value(v) when is_map(v) and not is_struct(v) do
    Map.new(v, fn {k, val} -> {to_string(k), encode_value(val)} end)
  end

  defp encode_value(v) when is_list(v) do
    if Keyword.keyword?(v) do
      Map.new(v, fn {k, val} -> {Atom.to_string(k), encode_value(val)} end)
    else
      v |> Enum.take(20) |> Enum.map(&encode_value/1)
    end
  end

  defp encode_value(v), do: inspect(v, limit: 20, printable_limit: 256)

  defp strip_elixir_prefix("Elixir." <> rest), do: rest
  defp strip_elixir_prefix(other), do: other

  defp truncate(str, max) when is_binary(str) do
    if byte_size(str) <= max do
      str
    else
      <<head::binary-size(max), _::binary>> = str
      head <> "…"
    end
  end

  defp to_datetime({{y, m, d}, {h, mn, s, ms}}) do
    with {:ok, ndt} <- NaiveDateTime.new(y, m, d, h, mn, s, {ms * 1000, 6}),
         {:ok, dt} <- DateTime.from_naive(ndt, "Etc/UTC") do
      dt
    else
      _ -> DateTime.utc_now()
    end
  end

  defp to_datetime({{y, m, d}, {h, mn, s}}) do
    with {:ok, ndt} <- NaiveDateTime.new(y, m, d, h, mn, s),
         {:ok, dt} <- DateTime.from_naive(ndt, "Etc/UTC") do
      dt
    else
      _ -> DateTime.utc_now()
    end
  end

  defp to_datetime(%DateTime{} = dt), do: dt
  defp to_datetime(_), do: DateTime.utc_now()

  defp hostname do
    case :inet.gethostname() do
      {:ok, name} -> List.to_string(name)
      _ -> "unknown"
    end
  end

  defp source_label do
    Application.get_env(:prismatic, :observability_source, "elixir-logger")
  end
end
