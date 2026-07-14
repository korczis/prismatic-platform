defmodule Prismatic.PromptLibrary.RenderCacheKey do
  @moduledoc """
  Deterministic render cache-key computation (Phase 2; anticipates the Phase 5
  cache without building the cache itself).

  `compute/3` returns a SHA-256 hex digest over:

    * the version's content hash (`Prismatic.PromptLibrary.ContentHash.compute/1`),
    * the resolved variables (canonicalised, sensitive values protected), and
    * the (canonicalised) `opts`.

  Because canonicalisation recursively sorts map keys (reusing
  `Prismatic.PromptLibrary.ContentHash.canonicalize/1`), variable/opt key order
  never affects the key.

  ## Sensitive values — keyed hash, NOT literal redaction

  `Prismatic.PromptLibrary.VariableValidator.redact/2` replaces a sensitive
  value with the fixed literal `"[REDACTED]"` — correct for human-facing
  display/logging, but WRONG for a cache key: two distinct secrets for the same
  sensitive variable would collide to the same literal and therefore the same
  key, breaking cache correctness.

  So for cache-key material this module instead replaces each sensitive value
  with a **fixed-salt keyed hash**
  (`:crypto.mac(:hmac, :sha256, salt, value)`, truncated to 16 hex chars). Two
  distinct secrets yield two distinct placeholders (distinct keys), while the
  raw secret is never embedded in the key material. Non-sensitive values are
  included as-is.
  """

  alias Prismatic.PromptLibrary.ContentHash
  alias Prismatic.PromptLibrary.VariableValidator
  alias Prismatic.PromptLibrary.Version

  @salt "prompt_library_cache_salt_v1"
  @sensitive_hash_length 16

  @doc """
  Computes the render cache key for `version` + `resolved_variables` (+ `opts`).
  """
  @spec compute(Version.t(), map(), map() | keyword()) :: String.t()
  def compute(%Version{} = version, resolved_variables, opts \\ %{})
      when is_map(resolved_variables) do
    schema = version.variable_schema || %{}

    material = [
      ContentHash.compute(version),
      ContentHash.canonicalize(cache_variables(schema, resolved_variables)),
      ContentHash.canonicalize(normalize_opts(opts))
    ]

    material
    |> Jason.encode!()
    |> then(&:crypto.hash(:sha256, &1))
    |> Base.encode16(case: :lower)
  end

  # Replace sensitive values with a keyed hash; keep non-sensitive values as-is.
  defp cache_variables(schema, resolved) do
    Map.new(resolved, fn {name, value} ->
      if VariableValidator.sensitive?(schema, name) do
        {name, "sensitive:" <> keyed_hash(value)}
      else
        {name, value}
      end
    end)
  end

  defp keyed_hash(value) do
    :hmac
    |> :crypto.mac(:sha256, @salt, to_hash_input(value))
    |> Base.encode16(case: :lower)
    |> binary_part(0, @sensitive_hash_length)
  end

  defp to_hash_input(value) when is_binary(value), do: value
  defp to_hash_input(value), do: :erlang.term_to_binary(value)

  defp normalize_opts(opts) when is_map(opts), do: opts
  defp normalize_opts(opts) when is_list(opts), do: Map.new(opts)
  defp normalize_opts(_opts), do: %{}
end
