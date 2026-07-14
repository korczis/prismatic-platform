defmodule Prismatic.PromptLibrary.ContentHash do
  @moduledoc """
  Deterministic content hashing for canonical Prompt Library versions (Phase 1).

  The hash is computed over the **executable** content of a prompt version only:

    * `system_template`
    * `developer_template`
    * `user_template`
    * `assistant_prefill_template`
    * `variable_schema`
    * `defaults`
    * `execution_defaults`
    * `output_contract`

  Metadata fields (`changelog`, `examples`) are **excluded** — editing a
  changelog or adding an illustrative example must not change the content hash,
  because those do not alter what actually gets sent to a provider. This mirrors
  the domain distinction between executable content and descriptive metadata.

  ## Determinism / order-independence

  Elixir maps do not guarantee a stable iteration order across maps that were
  built by inserting the same keys in a different order. To make the hash a pure
  function of the *logical* content (and therefore reusable as a cache key
  later), the input is recursively canonicalised: every map — at every nesting
  depth, including inside `variable_schema` and nested maps in `defaults` — is
  converted to a list of `{key, value}` pairs sorted by a canonical string form
  of the key, before JSON encoding. Two maps with identical key/value pairs in
  different insertion order therefore produce byte-identical JSON and an
  identical SHA-256 digest.

  The public surface is `compute/1` (the content hash) plus `canonicalize/1`
  (the order-independent canonicalisation primitive), both pure functions, so
  the module is independently testable and reusable. `canonicalize/1` is
  deliberately public so that sibling modules
  (e.g. `Prismatic.PromptLibrary.RenderCacheKey`) can reuse the exact same
  recursive key-sorting canonicalisation for cache-key material instead of
  copy-pasting the logic.
  """

  @executable_fields [
    :system_template,
    :developer_template,
    :user_template,
    :assistant_prefill_template,
    :variable_schema,
    :defaults,
    :execution_defaults,
    :output_contract
  ]

  @doc """
  Computes the SHA-256 (lowercase hex) content hash of a version's executable
  content.

  Accepts either a `Prismatic.PromptLibrary.Version` struct or a plain map. For
  a map, both atom and string keys for the executable fields are honoured (atom
  keys take precedence when both are present). Any executable field that is
  absent is treated as `nil`.

  ## Examples

      iex> a = %{user_template: "Hello {{name}}", defaults: %{"a" => 1, "b" => 2}}
      iex> b = %{defaults: %{"b" => 2, "a" => 1}, user_template: "Hello {{name}}"}
      iex> Prismatic.PromptLibrary.ContentHash.compute(a) == Prismatic.PromptLibrary.ContentHash.compute(b)
      true
  """
  @spec compute(struct() | map()) :: String.t()
  def compute(version_or_map) do
    version_or_map
    |> executable_content()
    |> canonicalize()
    |> Jason.encode!()
    |> then(&:crypto.hash(:sha256, &1))
    |> Base.encode16(case: :lower)
  end

  # Extract just the executable fields into a plain map keyed by the field atom.
  @spec executable_content(struct() | map()) :: map()
  defp executable_content(source) do
    Map.new(@executable_fields, fn field ->
      {field, fetch_field(source, field)}
    end)
  end

  # Read a field from a struct/map supporting both atom and string keys.
  @spec fetch_field(struct() | map(), atom()) :: term()
  defp fetch_field(source, field) do
    cond do
      Map.has_key?(source, field) -> Map.get(source, field)
      Map.has_key?(source, Atom.to_string(field)) -> Map.get(source, Atom.to_string(field))
      true -> nil
    end
  end

  @doc """
  Recursively convert any nested map into a sorted list of `[key, value]` pairs
  so that JSON encoding is independent of map insertion order.

  Lists preserve their order (order IS semantically meaningful for lists), but
  their elements are canonicalised recursively. Structs are converted to plain
  maps (dropping `:__meta__`) before canonicalisation. Scalars pass through
  unchanged.

  This is a pure function reused by both `compute/1` and
  `Prismatic.PromptLibrary.RenderCacheKey` so the sort-keys-recursively logic
  lives in exactly one place.
  """
  @spec canonicalize(term()) :: term()
  def canonicalize(%_{} = struct) do
    struct
    |> Map.from_struct()
    |> Map.delete(:__meta__)
    |> canonicalize()
  end

  def canonicalize(map) when is_map(map) do
    map
    |> Enum.map(fn {k, v} -> {canonical_key(k), canonicalize(v)} end)
    |> Enum.sort_by(fn {k, _v} -> k end)
    |> Enum.map(fn {k, v} -> [k, v] end)
  end

  def canonicalize(list) when is_list(list) do
    Enum.map(list, &canonicalize/1)
  end

  def canonicalize(other), do: other

  # Normalise a key to a stable string form for deterministic sorting.
  @spec canonical_key(term()) :: String.t()
  defp canonical_key(key) when is_atom(key), do: Atom.to_string(key)
  defp canonical_key(key) when is_binary(key), do: key
  defp canonical_key(key), do: to_string(key)
end
