defmodule Prismatic.Dev.Cache.ResultCache do
  @moduledoc """
  Cache of validation-node results keyed by node id and input fingerprint.

  Records live at `results/<node_id>/<input_fingerprint>.json`. A record can
  satisfy a gate only when it is a `:pass`, its implementation version
  matches the node's current one, and its producer trust level is at or above
  the required level. `:fail` records are kept for diagnostics and surfaced
  as `{:cached_failure, record}` — they never satisfy anything.
  """

  alias Prismatic.Dev.Cache.{Layout, Trust}

  @id_pattern ~r/^[a-z0-9][a-z0-9_\-]{0,63}$/

  @typedoc "A cached validation result."
  @type t :: %__MODULE__{
          node: String.t(),
          node_impl_version: String.t(),
          input_fingerprint: String.t(),
          producer: %{context: String.t(), validation_level: String.t(), host: String.t()},
          source_tree: %{tree: String.t(), dirty?: boolean(), dirty_hash: String.t() | nil},
          scope: [String.t()],
          result: :pass | :fail,
          timestamp: String.t(),
          evidence_ref: String.t() | nil,
          inputs: map()
        }

  @enforce_keys [:node, :node_impl_version, :input_fingerprint, :result]
  defstruct node: nil,
            node_impl_version: nil,
            input_fingerprint: nil,
            producer: %{context: "local", validation_level: "LOCAL_UNVERIFIED", host: ""},
            source_tree: %{tree: "", dirty?: false, dirty_hash: nil},
            scope: [],
            result: nil,
            timestamp: nil,
            evidence_ref: nil,
            inputs: %{}

  @doc "Build a record from a map (atom or string keys), filling timestamp/host."
  @spec new(map()) :: t()
  def new(fields) when is_map(fields) do
    f = Map.new(fields, fn {k, v} -> {to_string(k), v} end)
    producer = Map.new(Map.get(f, "producer", %{}), fn {k, v} -> {to_string(k), v} end)
    tree = Map.new(Map.get(f, "source_tree", %{}), fn {k, v} -> {to_string(k), v} end)

    %__MODULE__{
      node: Map.get(f, "node"),
      node_impl_version: f |> Map.get("node_impl_version") |> stringify(),
      input_fingerprint: Map.get(f, "input_fingerprint"),
      producer: %{
        context: Map.get(producer, "context", "local"),
        validation_level: Map.get(producer, "validation_level", "LOCAL_UNVERIFIED"),
        host: Map.get(producer, "host") || host()
      },
      source_tree: %{
        tree: Map.get(tree, "tree", ""),
        dirty?: Map.get(tree, "dirty?", Map.get(tree, "dirty", false)) == true,
        dirty_hash: Map.get(tree, "dirty_hash")
      },
      scope: Map.get(f, "scope", []),
      result: parse_result(Map.get(f, "result")),
      timestamp: Map.get(f, "timestamp") || DateTime.to_iso8601(DateTime.utc_now()),
      evidence_ref: Map.get(f, "evidence_ref"),
      inputs: Map.get(f, "inputs", %{})
    }
  end

  @doc "Validate a record's identity fields and result."
  @spec validate(t()) :: {:ok, t()} | {:error, term()}
  def validate(%__MODULE__{} = r) do
    cond do
      not id?(r.node) ->
        {:error, {:invalid_node, r.node}}

      not Layout.valid_key?(r.input_fingerprint) ->
        {:error, {:invalid_fingerprint, r.input_fingerprint}}

      not is_binary(r.node_impl_version) or r.node_impl_version == "" ->
        {:error, :missing_impl_version}

      r.result not in [:pass, :fail] ->
        {:error, {:invalid_result, r.result}}

      not Trust.valid?(r.producer.validation_level) ->
        {:error, {:unknown_validation_level, r.producer.validation_level}}

      not is_list(r.scope) ->
        {:error, :invalid_scope}

      true ->
        {:ok, r}
    end
  end

  @doc "Persist a record (overwrites an existing one for the same node/fingerprint)."
  @spec put(t() | map()) :: {:ok, Path.t()} | {:error, term()}
  def put(%__MODULE__{} = record) do
    with {:ok, record} <- validate(record),
         :ok <- Layout.ensure(),
         dir = Path.join(Layout.results_dir(), record.node),
         :ok <- File.mkdir_p(dir) do
      path = Path.join(dir, result_file(record.input_fingerprint))
      tmp = IO.iodata_to_binary([path, ".", System.pid(), ".tmp"])

      with :ok <- File.write(tmp, encode(record)),
           :ok <- File.rename(tmp, path) do
        {:ok, path}
      end
    end
  end

  def put(fields) when is_map(fields), do: fields |> new() |> put()

  @doc """
  Fetch the record for `node`/`input_fingerprint` whose implementation version
  matches `impl_version`.

  Returns `{:ok, record}` for a pass, `{:cached_failure, record}` for a fail,
  `:miss` when absent or written by another implementation version, or
  `{:corrupt, reason}`.
  """
  @spec get(String.t(), String.t(), String.t()) ::
          {:ok, t()} | {:cached_failure, t()} | :miss | {:corrupt, term()}
  def get(node, impl_version, input_fingerprint) do
    with true <- id?(node) and Layout.valid_key?(input_fingerprint),
         :ok <- schema_ok(),
         path = Path.join([Layout.results_dir(), node, result_file(input_fingerprint)]),
         {:ok, json} <- File.read(path),
         {:ok, record} <- decode(json) do
      cond do
        record.node_impl_version != stringify(impl_version) -> :miss
        record.result == :pass -> {:ok, record}
        true -> {:cached_failure, record}
      end
    else
      false -> :miss
      {:error, :enoent} -> :miss
      {:error, reason} -> {:corrupt, reason}
    end
  end

  @doc """
  The most recently written record for `node`, across every input fingerprint
  it has ever been recorded under — used to explain a miss (`Reuse.decide/4`)
  by naming which input moved since the last run, rather than only reporting
  "no record at this exact key". `:none` when the node has no records at all
  or its result directory cannot be listed.
  """
  @spec latest(String.t()) :: {:ok, t()} | :none
  def latest(node) do
    with true <- id?(node),
         :ok <- schema_ok(),
         dir = Path.join(Layout.results_dir(), node),
         {:ok, files} <- File.ls(dir) do
      files
      |> Enum.filter(&String.ends_with?(&1, ".json"))
      |> Enum.flat_map(&read_record(dir, &1))
      |> Enum.flat_map(&with_parsed_timestamp/1)
      |> Enum.max_by(&elem(&1, 0), DateTime, fn -> nil end)
      |> case do
        nil -> :none
        {_dt, record} -> {:ok, record}
      end
    else
      _ -> :none
    end
  end

  # `[{DateTime.t(), record}]` when `record.timestamp` parses; `[]` otherwise
  # — records are always written with `DateTime.to_iso8601/1` by `new/1`
  # (line above), so this only drops a record on the same "tolerate a
  # malformed sibling" terms `read_record/2` already applies to I/O/decode
  # errors, rather than letting a bad timestamp silently win a string
  # comparison against a well-formed one.
  defp with_parsed_timestamp(record) do
    case DateTime.from_iso8601(record.timestamp || "") do
      {:ok, dt, _offset} -> [{dt, record}]
      {:error, _reason} -> []
    end
  end

  # `[record]` on a readable, decodable file; `[]` on any I/O or decode error
  # — a corrupt or unreadable record must not stop `latest/1` from finding a
  # good one among its siblings.
  defp read_record(dir, file) do
    with {:ok, json} <- dir |> Path.join(file) |> File.read(),
         {:ok, record} <- decode(json) do
      [record]
    else
      _ -> []
    end
  end

  @doc """
  Whether `record` can satisfy a gate requiring `required_level`: only `:pass`
  records at or above the level qualify.

  ## Examples

      iex> r = %Prismatic.Dev.Cache.ResultCache{node: "n", node_impl_version: "1",
      ...>   input_fingerprint: "x", result: :pass,
      ...>   producer: %{context: "ci", validation_level: "CI_VALIDATED", host: "h"}}
      iex> Prismatic.Dev.Cache.ResultCache.satisfies?(r, "LOCAL_VALIDATED")
      true
      iex> Prismatic.Dev.Cache.ResultCache.satisfies?(%{r | result: :fail}, "LOCAL_UNVERIFIED")
      false
  """
  @spec satisfies?(t(), String.t()) :: boolean()
  def satisfies?(%__MODULE__{result: :pass, producer: %{validation_level: level}}, required) do
    Trust.satisfies?(level, required)
  end

  def satisfies?(%__MODULE__{}, _required), do: false

  @doc "Encode a record as JSON."
  @spec encode(t()) :: String.t()
  def encode(%__MODULE__{} = r) do
    r
    |> Map.from_struct()
    |> Map.update!(:result, &Atom.to_string/1)
    |> Map.update!(:source_tree, fn tree ->
      tree |> Map.delete(:dirty?) |> Map.put(:dirty, tree.dirty?)
    end)
    |> JSON.encode!()
  end

  @doc "Decode and validate a record from JSON."
  @spec decode(String.t()) :: {:ok, t()} | {:error, term()}
  def decode(json) do
    case JSON.decode(json) do
      {:ok, map} when is_map(map) -> map |> new() |> validate()
      {:ok, other} -> {:error, {:not_an_object, other}}
      {:error, reason} -> {:error, {:json, reason}}
    end
  end

  # ── internals ──────────────────────────────────────────────────────────────

  defp schema_ok do
    case Layout.check_schema() do
      :ok -> :ok
      {:error, :no_root} -> {:error, :enoent}
      {:error, :schema_mismatch} -> {:error, :schema_mismatch}
    end
  end

  defp id?(value), do: is_binary(value) and Regex.match?(@id_pattern, value)

  defp parse_result(:pass), do: :pass
  defp parse_result(:fail), do: :fail
  defp parse_result("pass"), do: :pass
  defp parse_result("fail"), do: :fail
  defp parse_result(other), do: other

  defp stringify(nil), do: nil
  defp stringify(v) when is_binary(v), do: v
  defp stringify(v) when is_integer(v), do: Integer.to_string(v)
  defp stringify(v), do: inspect(v)

  defp host do
    {:ok, name} = :inet.gethostname()
    List.to_string(name)
  end

  defp result_file(input_fingerprint), do: IO.iodata_to_binary([input_fingerprint, ".json"])
end
