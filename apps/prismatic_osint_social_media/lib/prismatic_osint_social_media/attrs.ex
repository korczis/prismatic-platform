defmodule PrismaticOsintSocialMedia.Attrs do
  @moduledoc """
  Attribute lookup for the governance constructors.

  `Map.get(attrs, :key) || Map.get(attrs, "key", default)` treats an explicit
  `false` or `nil` as absent and silently substitutes the default — an explicit
  `emergency_stop: false` is harmless, but an explicit `valid_until: nil` became
  a 30-day grant. `fetch/3` decides by key presence instead: a present key
  returns its value, whatever it is, and only an absent key yields the default.
  The atom key wins over the string key when both are present.
  """

  @doc "The value under `key` (atom) or its string form; `default` only when neither is present."
  @spec fetch(map(), atom(), term()) :: term()
  def fetch(attrs, key, default \\ nil) when is_map(attrs) and is_atom(key) do
    case attrs do
      %{^key => value} ->
        value

      _ ->
        case Map.fetch(attrs, Atom.to_string(key)) do
          {:ok, value} -> value
          :error -> default
        end
    end
  end

  @doc """
  True for a proper list whose every entry is a non-empty binary (`[]`
  included). Walks the list itself, so an improper list is `false`, not a crash.
  """
  @spec string_list?(term()) :: boolean()
  def string_list?([]), do: true
  def string_list?([entry | rest]), do: non_empty_string?(entry) and string_list?(rest)
  def string_list?(_other), do: false

  @doc "True for a non-empty binary."
  @spec non_empty_string?(term()) :: boolean()
  def non_empty_string?(value), do: is_binary(value) and value != ""

  @doc """
  Prepends to `errors` the error for a required identity `field` whose value is
  not a non-empty binary: `"<field> is required"` for `nil`/`""`, otherwise
  `"<field> must be a string, got: ..."`.
  """
  @spec required_string_errors([String.t()], term(), String.t()) :: [String.t()]
  def required_string_errors(errors, value, field) do
    cond do
      non_empty_string?(value) -> errors
      value in [nil, ""] -> ["#{field} is required" | errors]
      true -> ["#{field} must be a string, got: #{inspect(value)}" | errors]
    end
  end

  @doc """
  Prepends to `errors` the error for the list under `key` (absent → `default`)
  unless it is a proper list of non-empty binaries.
  """
  @spec string_list_errors([String.t()], map(), atom(), list()) :: [String.t()]
  def string_list_errors(errors, attrs, key, default \\ []) do
    case fetch(attrs, key, default) do
      list when is_list(list) ->
        if string_list?(list),
          do: errors,
          else: ["#{key} entries must be non-empty strings, got: #{inspect(list)}" | errors]

      other ->
        ["#{key} must be a list, got: #{inspect(other)}" | errors]
    end
  end

  @doc """
  Prepends to `errors` the error for a policy `field` that is neither `nil` nor
  a plain map: atom/string keys, and values that are strings, numbers,
  booleans, atoms (`nil` included), integers, or proper lists and maps of the
  same. Floats, structs, pids, functions, references, tuples and improper
  lists are refused.
  """
  @spec policy_map_errors([String.t()], term(), String.t()) :: [String.t()]
  def policy_map_errors(errors, nil, _field), do: errors

  def policy_map_errors(errors, policy, field) when is_map(policy) and not is_struct(policy) do
    if plain_map?(policy),
      do: errors,
      else: ["#{field} must hold only atom/string keys and plain data" | errors]
  end

  def policy_map_errors(errors, other, field) do
    ["#{field} must be a map or nil, got: #{inspect(other)}" | errors]
  end

  defp plain_map?(map) do
    Enum.all?(map, fn {k, v} -> (is_atom(k) or is_binary(k)) and plain_data?(v) end)
  end

  defp plain_data?(v) when is_map(v) and not is_struct(v), do: plain_map?(v)
  defp plain_data?(v) when is_list(v), do: plain_list?(v)
  # Integers, not numbers: a float has no single canonical encoding under a
  # MAC (-0.0 vs 0.0), so it is refused. Callers (audited 2026-09-30): only
  # AuthorizationContext.data_handling_policy and RestrictedEngagement
  # evidence_policy/audit_policy use policy_map_errors/3; those records are
  # built in-VM and never persisted, so no stored float-bearing policy exists.
  # RoE rate_limits are validated separately as non-negative integers.
  defp plain_data?(v), do: is_binary(v) or is_integer(v) or is_atom(v)

  # Walks the list itself so an improper list is `false`, not a crash.
  defp plain_list?([]), do: true
  defp plain_list?([v | rest]), do: plain_data?(v) and plain_list?(rest)
  defp plain_list?(_improper), do: false

  @doc """
  `dt` in UTC with microsecond precision (`{us, 6}`), so two `DateTime`s for the
  same instant encode to the same bytes under a MAC whatever their zone or
  precision. `nil` and non-`DateTime`s pass through (validation rejects those).
  """
  @spec canonical_datetime(term()) :: term()
  def canonical_datetime(%DateTime{} = dt),
    do: dt |> DateTime.to_unix(:microsecond) |> DateTime.from_unix!(:microsecond)

  def canonical_datetime(other), do: other

  @doc "True when `key` or its string form is present in `attrs`."
  @spec present?(map(), atom()) :: boolean()
  def present?(attrs, key) when is_map(attrs) and is_atom(key) do
    Map.has_key?(attrs, key) or Map.has_key?(attrs, Atom.to_string(key))
  end
end
