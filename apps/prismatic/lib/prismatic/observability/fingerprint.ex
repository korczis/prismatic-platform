defmodule Prismatic.Observability.Fingerprint do
  @moduledoc """
  Deterministic fingerprint for log/event clustering.

  Two events with the same fingerprint represent "the same kind of
  thing" — different timestamps, different request_ids, but the same
  underlying failure or signal. Fingerprints power:

    * UI grouping ("you've seen this 47 times in the last hour")
    * Autoheal candidate detection (a fingerprint that fires N times
      in M minutes is a remediation target)
    * Noise control (rate-limit per fingerprint, not per message)

  ## Inputs

  Fingerprint is derived from:

    1. `kind` — `:crash | :log | :startup | …` (1 byte category)
    2. `module` — qualified module name if present
    3. `event_type` — domain-specific tag if set (e.g. `"osint.bootstrap"`)
    4. `level` — only for log events (so `info` "starting" and `error`
       "failed to start" don't collide)
    5. **normalized message** — message stripped of all
       distinguishing tokens (UUIDs, integers, hex, paths, request
       IDs, durations) so that "request abc-123 took 42ms" and
       "request def-456 took 89ms" share a fingerprint.

  All inputs are concatenated, SHA-256 hashed, and the first 16 hex
  characters are returned. Stable across releases (no timestamps in
  hash, no environmental state).

  ## Examples

      iex> Fingerprint.compute(%{
      ...>   kind: :crash,
      ...>   module: "MyApp.Worker",
      ...>   level: :error,
      ...>   message: "** (DBConnection.ConnectionError) timeout 30000ms"
      ...> })
      "1a4d8b2c5e7f9a3b"

      iex> Fingerprint.compute(%{
      ...>   kind: :crash,
      ...>   module: "MyApp.Worker",
      ...>   level: :error,
      ...>   message: "** (DBConnection.ConnectionError) timeout 60000ms"
      ...> })
      "1a4d8b2c5e7f9a3b"   # same fingerprint — only the duration differs
  """

  @doc """
  Compute a 16-char hex fingerprint from the relevant fields of a log
  event. All inputs are optional; empty inputs are treated as empty
  strings.
  """
  @spec compute(map()) :: binary()
  def compute(fields) when is_map(fields) do
    payload =
      [
        normalize(Map.get(fields, :kind) || Map.get(fields, "kind") || "log"),
        normalize(Map.get(fields, :module) || Map.get(fields, "module")),
        normalize(Map.get(fields, :event_type) || Map.get(fields, "event_type")),
        normalize(Map.get(fields, :level) || Map.get(fields, "level")),
        normalize_message(Map.get(fields, :message) || Map.get(fields, "message"))
      ]
      |> Enum.join("|")

    :crypto.hash(:sha256, payload)
    |> Base.encode16(case: :lower)
    |> binary_part(0, 16)
  end

  @doc """
  Normalize a message string by removing tokens that would otherwise
  prevent two semantically-equivalent log lines from clustering.
  Stable: same input always returns same output.

  Strips:
    * UUIDs
    * hex strings ≥ 8 chars
    * integers ≥ 4 digits (we keep `:80`-style port numbers)
    * absolute file paths
    * standalone integers followed by `ms` / `bytes` / `s`
    * `(in N us)` style microsecond reports
  """
  @spec normalize_message(binary() | nil) :: binary()
  def normalize_message(nil), do: ""

  def normalize_message(msg) when is_binary(msg) do
    msg
    |> String.slice(0, 2048)
    |> String.replace(
      ~r/\b[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\b/i,
      "<UUID>"
    )
    |> String.replace(~r/\b[0-9a-f]{8,}\b/i, "<HEX>")
    |> String.replace(~r/\d+\s*(ms|µs|us|ns|s|bytes|kb|mb|gb)\b/i, "<DURATION>")
    |> String.replace(~r/\b\d{4,}\b/, "<NUM>")
    |> String.replace(~r{\s/(?:home|var|tmp|opt|usr|etc|Users)/[^\s]+}, " <PATH>")
    |> String.replace(~r/\(in \d+ us\)/, "(in <NUM> us)")
    |> String.trim()
  end

  defp normalize(nil), do: ""
  defp normalize(v) when is_atom(v), do: Atom.to_string(v)
  defp normalize(v) when is_binary(v), do: String.slice(v, 0, 256)
  defp normalize(v), do: inspect(v, limit: 5)
end
