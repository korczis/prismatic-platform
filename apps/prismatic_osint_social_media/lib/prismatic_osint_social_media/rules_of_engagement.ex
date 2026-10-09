defmodule PrismaticOsintSocialMedia.RulesOfEngagement do
  @moduledoc """
  First-class representation of Rules of Engagement (RoE) for authorized operations.

  ## Constraints the policy engine cannot check

  `allowed_data`, `forbidden_data`, `account_scope`, `infrastructure_scope` and
  `retention_days` describe limits no `OperationRequest` field states anything
  about (a request declares a sensitivity level, `data_classification`, not the
  data categories these fields name). They are therefore **unset by default**
  (`[]` / `nil`); a consumer that cannot enforce them, such as `PolicyEngine`,
  is expected to refuse a request under a RoE that sets any of them rather
  than silently ignore the limit.

  `time_window` (`{from, until}`, both `DateTime`) bounds the RoE in time;
  `within_time_window?/2` checks it. `allow_production` (default `false`) is
  the explicit opt-in a dual-use check can require before an `:owned_asset`
  authority runs a dual-use capability against `:production`.

  ## Validated, plain data

  A RoE is MACed as part of every `AuthorizationContext` and
  `RestrictedEngagement` that embeds it, so `new/1` accepts only plain data and
  never coerces: `id` is a non-empty string; `target_set` and `allowed_actions`
  are non-empty lists of non-empty strings; `forbidden_actions`,
  `account_scope`, `infrastructure_scope`, `allowed_data`, `forbidden_data` and
  `escalation_contacts` are lists of non-empty strings; `rate_limits` is a map
  of atom/string keys to non-negative integers (omitted means the default
  throttle; an explicit `nil` is rejected so throttling is never switched off
  by accident, and only an explicit `%{}` declares no limits); `evidence_capture`,
  `emergency_stop` and `allow_production` are booleans. Anything else is an
  error, not converted with `to_string/1`.
  """

  alias PrismaticOsintSocialMedia.Attrs

  # A pattern or target containing any of these is not a bare host.
  @non_host_chars ["/", "@", "?", "#"]

  @optional_lists [
    :forbidden_actions,
    :account_scope,
    :infrastructure_scope,
    :allowed_data,
    :forbidden_data,
    :escalation_contacts
  ]

  @default_rate_limits %{max_requests_per_minute: 30, burst: 5}

  @enforce_keys [:id, :target_set, :allowed_actions]
  defstruct [
    :id,
    :target_set,
    allowed_actions: [],
    forbidden_actions: [],
    rate_limits: %{max_requests_per_minute: 30, burst: 5},
    time_window: nil,
    account_scope: [],
    infrastructure_scope: [],
    allowed_data: [],
    forbidden_data: [],
    evidence_capture: true,
    escalation_contacts: [],
    emergency_stop: false,
    allow_production: false,
    retention_days: nil
  ]

  @type t :: %__MODULE__{
          id: String.t(),
          target_set: list(String.t()),
          allowed_actions: list(String.t()),
          forbidden_actions: list(String.t()),
          rate_limits: %{optional(atom() | String.t()) => non_neg_integer()},
          time_window: {DateTime.t(), DateTime.t()} | nil,
          account_scope: list(String.t()),
          infrastructure_scope: list(String.t()),
          allowed_data: list(String.t()),
          forbidden_data: list(String.t()),
          evidence_capture: boolean(),
          escalation_contacts: list(String.t()),
          emergency_stop: boolean(),
          allow_production: boolean(),
          retention_days: pos_integer() | nil
        }

  @doc """
  Constructs a new RulesOfEngagement struct with validation.
  """
  @spec new(term()) :: {:ok, t()} | {:error, list(String.t())}
  def new(attrs) when is_map(attrs) do
    id = Attrs.fetch(attrs, :id)
    target_set = Attrs.fetch(attrs, :target_set, [])
    allowed_actions = Attrs.fetch(attrs, :allowed_actions, [])
    time_window = Attrs.fetch(attrs, :time_window)
    emergency_stop = Attrs.fetch(attrs, :emergency_stop, false)
    allow_production = Attrs.fetch(attrs, :allow_production, false)
    retention_days = Attrs.fetch(attrs, :retention_days)
    rate_limits = Attrs.fetch(attrs, :rate_limits, @default_rate_limits)
    evidence_capture = Attrs.fetch(attrs, :evidence_capture, true)

    errors =
      []
      |> then(&id_error(id, &1))
      |> then(&list_error(target_set, "target_set", &1))
      |> then(&pattern_errors(target_set, &1))
      |> then(&list_error(allowed_actions, "allowed_actions", &1))
      |> then(&string_entries_error(allowed_actions, "allowed_actions", &1))
      |> then(&time_window_error(time_window, &1))
      |> then(&boolean_error(emergency_stop, "emergency_stop", &1))
      |> then(&boolean_error(allow_production, "allow_production", &1))
      |> then(&boolean_error(evidence_capture, "evidence_capture", &1))
      |> then(&rate_limits_error(rate_limits, &1))
      |> then(&retention_error(retention_days, &1))
      |> then(fn errs ->
        Enum.reduce(@optional_lists, errs, &optional_list_error(attrs, &1, &2))
      end)

    if errors == [] do
      roe = %__MODULE__{
        id: id,
        target_set: target_set,
        allowed_actions: allowed_actions,
        forbidden_actions: Attrs.fetch(attrs, :forbidden_actions, []),
        rate_limits: rate_limits,
        time_window: canonical_window(time_window),
        account_scope: Attrs.fetch(attrs, :account_scope, []),
        infrastructure_scope: Attrs.fetch(attrs, :infrastructure_scope, []),
        allowed_data: Attrs.fetch(attrs, :allowed_data, []),
        forbidden_data: Attrs.fetch(attrs, :forbidden_data, []),
        evidence_capture: evidence_capture,
        escalation_contacts: Attrs.fetch(attrs, :escalation_contacts, []),
        emergency_stop: emergency_stop,
        allow_production: allow_production,
        retention_days: retention_days
      }

      {:ok, roe}
    else
      {:error, Enum.reverse(errors)}
    end
  end

  def new(other) do
    {:error, ["rules of engagement attributes must be a map, got: #{inspect(other)}"]}
  end

  @doc """
  Re-validates a `%RulesOfEngagement{}` with exactly the checks of `new/1`, by
  running its fields back through `new/1`, and returns the rebuilt struct. A RoE
  carries no MAC of its own, so a struct built by hand or edited after `new/1`
  is only as good as its fields; this is how the constructors that embed and MAC
  one (`AuthorizationContext`, `RestrictedEngagement`) refuse a bad one.
  """
  @spec validate(t()) :: {:ok, t()} | {:error, list(String.t())}
  def validate(%__MODULE__{} = roe), do: roe |> Map.from_struct() |> new()

  @doc """
  The RoE a governance constructor embeds: a `%RulesOfEngagement{}` re-validated
  with `validate/1`, or a plain map built with `new/1`. `nil`, any other struct
  and any other term are errors. Errors are prefixed for the embedding record.
  """
  @spec embed(term()) :: {:ok, t()} | {:error, String.t()}
  def embed(%__MODULE__{} = roe), do: embedded(validate(roe))
  def embed(map) when is_map(map) and not is_struct(map), do: embedded(new(map))
  def embed(nil), do: {:error, "rules_of_engagement is required"}

  def embed(other) do
    {:error, "rules_of_engagement must be a map or %RulesOfEngagement{}, got: #{inspect(other)}"}
  end

  defp embedded({:ok, roe}), do: {:ok, roe}

  defp embedded({:error, errors}),
    do: {:error, "invalid rules_of_engagement: #{Enum.join(errors, ", ")}"}

  defp id_error(id, errors) when is_binary(id) and id != "", do: errors
  defp id_error(id, errors) when id in [nil, ""], do: ["id is required" | errors]
  defp id_error(id, errors), do: ["id must be a string, got: #{inspect(id)}" | errors]

  defp optional_list_error(attrs, key, errors) do
    case Attrs.fetch(attrs, key, []) do
      list when is_list(list) -> string_entries_error(list, key, errors)
      _other -> ["#{key} must be a list" | errors]
    end
  end

  # A non-list is reported by the caller's own list check.
  defp string_entries_error(list, field, errors) when is_list(list) do
    if Attrs.string_list?(list),
      do: errors,
      else: ["#{field} entries must be non-empty strings, got: #{inspect(list)}" | errors]
  end

  defp string_entries_error(_other, _field, errors), do: errors

  defp rate_limits_error(limits, errors) when is_map(limits) and not is_struct(limits) do
    if Enum.all?(limits, &rate_limit?/1),
      do: errors,
      else: [rate_limits_message(limits) | errors]
  end

  defp rate_limits_error(other, errors), do: [rate_limits_message(other) | errors]

  defp rate_limit?({key, value}),
    do: (is_atom(key) or is_binary(key)) and is_integer(value) and value >= 0

  defp rate_limits_message(value) do
    "rate_limits must be a map of atom/string keys to non-negative integers, got: " <>
      inspect(value)
  end

  # UTC, microsecond precision: the RoE is MACed inside every record embedding it.
  defp canonical_window({from, until}),
    do: {Attrs.canonical_datetime(from), Attrs.canonical_datetime(until)}

  defp canonical_window(nil), do: nil
  # Only validated windows reach here; anything else is left for
  # time_window_error/2 to report rather than crashing.
  defp canonical_window(other), do: other

  defp time_window_error(nil, errors), do: errors

  defp time_window_error({%DateTime{} = from, %DateTime{} = until}, errors) do
    if DateTime.compare(from, until) == :gt,
      do: ["time_window must not end before it starts" | errors],
      else: errors
  end

  defp time_window_error(other, errors) do
    ["time_window must be nil or {DateTime, DateTime}, got: #{inspect(other)}" | errors]
  end

  defp boolean_error(value, _field, errors) when is_boolean(value), do: errors
  defp boolean_error(_value, field, errors), do: ["#{field} must be a boolean" | errors]

  defp retention_error(nil, errors), do: errors
  defp retention_error(days, errors) when is_integer(days) and days > 0, do: errors

  defp retention_error(_days, errors),
    do: ["retention_days must be nil or a positive integer" | errors]

  defp pattern_errors(patterns, errors) when is_list(patterns) do
    if Attrs.string_list?(patterns) do
      Enum.reduce(patterns, errors, fn pattern, acc ->
        if valid_pattern?(pattern), do: acc, else: [invalid_pattern_message(pattern) | acc]
      end)
    else
      ["target_set entries must be non-empty strings, got: #{inspect(patterns)}" | errors]
    end
  end

  defp pattern_errors(_patterns, errors), do: errors

  # `**` only as a trailing `/**` of a URL pattern, and only once.
  defp valid_pattern?(pattern) when is_binary(pattern) do
    case :binary.matches(pattern, "**") do
      [] ->
        true

      [{pos, 2}] ->
        String.contains?(pattern, "://") and String.ends_with?(pattern, "/**") and
          pos == byte_size(pattern) - 2

      _several ->
        false
    end
  end

  defp list_error([], field, errors), do: ["#{field} cannot be empty" | errors]
  defp list_error(list, _field, errors) when is_list(list), do: errors
  defp list_error(_other, field, errors), do: ["#{field} must be a list" | errors]

  @doc """
  Checks whether a given target is permitted within this RoE.

  Matching is exact (case-insensitive) unless the pattern contains a `*`
  wildcard. Substring matching is deliberately **not** used: a RoE scoped to
  `corp.internal` must not silently admit `corp.internal.attacker.com`, which is
  a scope escape, not a convenience.

  Wildcards are anchored and never cross a boundary. Matching is pure
  string/segment comparison — no regular expressions are compiled per call:

    * a pattern that is exactly `*` admits every target. This is deliberate
      and matches the other governance allow-lists (`"*"` in
      `permitted_capabilities`, `capability_grants`, `allowed_actions`): the RoE
      `target_set`, the context's `target_scope` and the engagement's
      `target_scope` are separate layers meant to be enforced together, so `*`
      in one of them means "this layer does not narrow the scope", not
      "anything goes". Only the whole pattern
      `*` is special; `*` inside any other pattern stays within one label or
      segment;
    * in a URL pattern (`scheme://host/path`), exact or wildcard, pattern and
      target are both parsed as URIs and compared component by component — the
      same comparison for both. The scheme and host are compared
      case-insensitively, the port explicitly (after the scheme's default is
      filled in, so `https://h` and `https://h:443` are equal), and the path
      case-sensitively, segment by segment. `*` in the host matches within
      exactly one DNS label, `*` in the path matches within exactly one path
      segment, and a final `/**` matches any remaining path (including none).
      Targets with userinfo, and paths with `.`/`..` segments, are refused; a
      trailing `/` is ignored on both the pattern and the target; a trailing
      `.` on either host is ignored. A pattern with a query admits only a
      target with that exact query; a pattern without one ignores the target's
      query. The fragment is ignored;
    * any other pattern is a bare host (`corp.internal`, `*.corp.internal`,
      optionally `host:port`). It matches the target's host only: the target
      must itself be a bare host (no scheme, path or userinfo), a trailing `.`
      is stripped from both, and the target's port is stripped — unless the
      pattern names a port, in which case the target must carry that port. `*`
      matches within exactly one `.`-separated label.

  `**` anywhere but the final segment of a URL pattern's path is rejected by
  `new/1`, and such a pattern (e.g. in a scope list that did not pass through
  `new/1`) admits nothing.
  """
  @spec target_allowed?(t(), String.t()) :: boolean()
  def target_allowed?(%__MODULE__{target_set: targets}, target) when is_binary(target) do
    target_matches?(targets, target)
  end

  @doc """
  True when any pattern in `patterns` admits `target`, with the matching rules of
  `target_allowed?/2`. An empty list admits nothing. Meant for the other scope
  lists too (`AuthorizationContext.target_scope`, `RestrictedEngagement.target_scope`).
  """
  @spec target_matches?([String.t()], String.t()) :: boolean()
  def target_matches?(patterns, target) when is_list(patterns) and is_binary(target) do
    Enum.any?(patterns, &(is_binary(&1) and pattern_allows?(&1, target)))
  end

  @doc "True when `now` lies inside the RoE `time_window` (inclusive); always true without one."
  @spec within_time_window?(t(), DateTime.t()) :: boolean()
  def within_time_window?(%__MODULE__{time_window: nil}, _now), do: true

  def within_time_window?(
        %__MODULE__{time_window: {%DateTime{} = from, %DateTime{} = until}},
        now
      ) do
    DateTime.compare(now, from) != :lt and DateTime.compare(now, until) != :gt
  end

  # A malformed window (a hand-built struct) admits nothing.
  def within_time_window?(%__MODULE__{}, _now), do: false

  defp pattern_allows?("*", _target), do: true

  defp pattern_allows?(pattern, target) do
    cond do
      not valid_pattern?(pattern) ->
        false

      # Exact and wildcard URL patterns share one parsed comparison.
      String.contains?(pattern, "://") ->
        url_pattern_allows?(URI.parse(pattern), URI.parse(target))

      not String.contains?(pattern, @non_host_chars) ->
        host_pattern_allows?(pattern, target)

      # Neither a URL nor a bare host: exact, or `*` within one label.
      not String.contains?(pattern, "*") ->
        String.downcase(pattern) == String.downcase(target)

      true ->
        glob?(String.downcase(pattern), String.downcase(target), &label_char?/1)
    end
  end

  defp url_pattern_allows?(
         %URI{
           scheme: p_scheme,
           host: p_host,
           port: p_port,
           path: p_path,
           query: p_query,
           userinfo: nil
         },
         %URI{
           scheme: t_scheme,
           host: t_host,
           port: t_port,
           path: t_path,
           query: t_query,
           userinfo: nil
         }
       )
       when is_binary(p_scheme) and is_binary(p_host) and is_binary(t_scheme) and
              is_binary(t_host) do
    String.downcase(p_scheme) == String.downcase(t_scheme) and p_port == t_port and
      host_allows?(p_host, t_host) and path_allows?(p_path, t_path) and
      (is_nil(p_query) or p_query == t_query)
  end

  defp url_pattern_allows?(_pattern, _target), do: false

  # A bare host pattern against a bare host target, ports split off both.
  defp host_pattern_allows?(pattern, target) do
    with false <- String.contains?(target, @non_host_chars),
         {:ok, p_host, p_port} <- split_port(pattern),
         {:ok, t_host, t_port} <- split_port(target) do
      (is_nil(p_port) or p_port == t_port) and host_allows?(p_host, t_host)
    else
      _no_match -> false
    end
  end

  defp split_port(hostport) do
    case String.split(hostport, ":") do
      [host] ->
        {:ok, host, nil}

      [host, port] when port != "" ->
        if digits?(port), do: {:ok, host, String.to_integer(port)}, else: :error

      _other ->
        :error
    end
  end

  defp digits?(string), do: string |> String.to_charlist() |> Enum.all?(&(&1 in ?0..?9))

  # Label by label, case-insensitive, one trailing `.` ignored on both sides.
  defp host_allows?(pattern_host, target_host) do
    p_labels = host_labels(pattern_host)
    t_labels = host_labels(target_host)

    length(p_labels) == length(t_labels) and
      Enum.all?(Enum.zip(p_labels, t_labels), fn {p, t} ->
        t != "" and glob?(p, t, &label_char?/1)
      end)
  end

  defp host_labels(host) do
    host
    |> String.downcase()
    |> then(&if(String.ends_with?(&1, "."), do: binary_part(&1, 0, byte_size(&1) - 1), else: &1))
    |> String.split(".")
  end

  defp label_char?(c), do: c in ?a..?z or c in ?0..?9 or c in [?_, ?-]

  defp path_allows?(pattern_path, target_path) do
    pattern = trim_path(pattern_path)
    target = trim_path(target_path)

    {prefix, subtree?} =
      if String.ends_with?(pattern, "/**"),
        do: {binary_part(pattern, 0, byte_size(pattern) - 3), true},
        else: {pattern, false}

    p_segments = String.split(prefix, "/")
    t_segments = String.split(target, "/")

    not dot_segments?(target) and segments_allow?(p_segments, t_segments, subtree?)
  end

  defp segments_allow?([], [], _subtree?), do: true
  defp segments_allow?([], _rest, subtree?), do: subtree?
  defp segments_allow?([_ | _], [], _subtree?), do: false

  defp segments_allow?([p | p_rest], [t | t_rest], subtree?) do
    glob?(p, t, &(&1 != ?/)) and segments_allow?(p_rest, t_rest, subtree?)
  end

  # `*` matches one or more characters for which `char_ok?` holds; every other
  # character matches itself.
  defp invalid_pattern_message(pattern) do
    "target_set pattern #{inspect(pattern)} is invalid: `**` is allowed only as the final " <>
      "path segment of a URL pattern (`scheme://host/path/**`)"
  end

  defp glob?(<<>>, <<>>, _char_ok?), do: true
  defp glob?(<<?*, rest::binary>>, target, char_ok?), do: star?(rest, target, char_ok?)

  defp glob?(<<c, p_rest::binary>>, <<c, t_rest::binary>>, char_ok?),
    do: glob?(p_rest, t_rest, char_ok?)

  defp glob?(_pattern, _target, _char_ok?), do: false

  # The star consumes at least one character, then tries every split point.
  defp star?(rest, <<c, t_rest::binary>>, char_ok?) do
    char_ok?.(c) and (glob?(rest, t_rest, char_ok?) or star?(rest, t_rest, char_ok?))
  end

  defp star?(_rest, <<>>, _char_ok?), do: false

  defp trim_path(nil), do: ""
  defp trim_path(path), do: String.trim_trailing(path, "/")

  # `/in/../admin` or `/in/%2e%2e/admin` would leave the scoped subtree once the
  # server normalizes it. A path is also refused when it cannot be decoded
  # unambiguously: a malformed escape (`%`, `%zz`), an encoded separator
  # (`%2f`, `%5c`) or a backslash, which some servers treat as `/`. The check
  # never raises, so the scope predicate stays fail-closed.
  defp dot_segments?(path) do
    path
    |> String.split("/")
    |> Enum.any?(&unsafe_segment?/1)
  end

  defp unsafe_segment?(segment) do
    case decode_segment(segment, []) do
      {:ok, decoded} ->
        decoded in [".", ".."] or String.contains?(decoded, ["/", "\\"])

      :error ->
        true
    end
  end

  defp decode_segment(<<>>, acc), do: {:ok, acc |> Enum.reverse() |> IO.iodata_to_binary()}

  defp decode_segment(<<?%, hi, lo, rest::binary>>, acc) do
    case {hex_value(hi), hex_value(lo)} do
      {h, l} when is_integer(h) and is_integer(l) -> decode_segment(rest, [h * 16 + l | acc])
      _ -> :error
    end
  end

  defp decode_segment(<<?%, _rest::binary>>, _acc), do: :error
  defp decode_segment(<<c, rest::binary>>, acc), do: decode_segment(rest, [c | acc])

  defp hex_value(c) when c in ?0..?9, do: c - ?0
  defp hex_value(c) when c in ?a..?f, do: c - ?a + 10
  defp hex_value(c) when c in ?A..?F, do: c - ?A + 10
  defp hex_value(_c), do: nil

  @doc """
  Checks whether an action is permitted and not explicitly forbidden.

  A forbidden entry always wins over an allowed one, and `"*"` means every
  action on both lists: `forbidden_actions: ["*"]` (a freeze) denies everything,
  even where `allowed_actions` is `["*"]`.
  """
  @spec action_allowed?(t(), String.t()) :: boolean()
  def action_allowed?(%__MODULE__{allowed_actions: allowed, forbidden_actions: forbidden}, action)
      when is_binary(action) do
    not listed?(forbidden, action) and listed?(allowed, action)
  end

  defp listed?(actions, action), do: Enum.member?(actions, "*") or Enum.member?(actions, action)
end
