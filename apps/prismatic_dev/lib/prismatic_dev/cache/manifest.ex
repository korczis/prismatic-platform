defmodule Prismatic.Dev.Cache.Manifest do
  @moduledoc """
  Artifact manifest — pure data, JSON on disk, never evaluated.

  Fields mirror the consolidation report's artifact contract: what was built
  (`source`), under which toolchain/deps/config (`environment`), by whom and
  how trusted (`producer`), and the integrity record of the installed payload
  (`payload`). `validate/1` rejects anything that could smuggle a path or an
  oversized blob into the store.
  """

  alias Prismatic.Dev.Cache.{Layout, Trust}

  @max_string_bytes 4096
  @contexts ~w(local ci)

  @typedoc "Artifact manifest."
  @type t :: %__MODULE__{
          schema: pos_integer(),
          kind: String.t() | nil,
          key: String.t() | nil,
          source: %{repository: String.t(), base_sha: String.t(), tree: String.t()},
          environment: %{
            mix_env: String.t(),
            toolchain_fingerprint: String.t(),
            dependency_fingerprint: String.t(),
            compile_config_fingerprint: String.t()
          },
          producer: %{
            context: String.t(),
            validation_level: String.t(),
            host: String.t(),
            pid: String.t(),
            created_at: String.t()
          },
          payload: %{
            checksum: String.t(),
            logical_bytes: non_neg_integer(),
            file_count: non_neg_integer()
          },
          build_root: String.t() | nil,
          seed:
            %{
              optional(:fingerprint_version) => String.t(),
              build_dir: String.t(),
              build_seed_key: String.t(),
              project_fingerprint: String.t()
            }
            | nil
        }

  defstruct schema: 1,
            kind: nil,
            key: nil,
            source: %{repository: "", base_sha: "", tree: ""},
            environment: %{
              mix_env: "",
              toolchain_fingerprint: "",
              dependency_fingerprint: "",
              compile_config_fingerprint: ""
            },
            producer: %{
              context: "local",
              validation_level: "LOCAL_UNVERIFIED",
              host: "",
              pid: "",
              created_at: ""
            },
            payload: %{checksum: "", logical_bytes: 0, file_count: 0},
            # Build-seed provenance (`Prismatic.Dev.Seed`): the worktree root the
            # build was produced under, and the seed section used for selection.
            # Optional so artifacts of other kinds stay unchanged.
            build_root: nil,
            seed: nil

  @source_keys [:repository, :base_sha, :tree]
  @environment_keys [
    :mix_env,
    :toolchain_fingerprint,
    :dependency_fingerprint,
    :compile_config_fingerprint
  ]
  @producer_keys [:context, :validation_level, :host, :pid, :created_at]
  @payload_keys [:checksum, :logical_bytes, :file_count]
  @seed_keys [:build_dir, :build_seed_key, :project_fingerprint]
  # `fingerprint_version` (`Prismatic.Dev.Fingerprint.algorithm_version/0` as
  # a string) is optional so manifests written before it existed still decode;
  # `Prismatic.Dev.Seed.Select` reads its absence as version 1 (#2077).
  @seed_optional_keys [:fingerprint_version]

  @known_keys ([
                 :schema,
                 :kind,
                 :key,
                 :source,
                 :environment,
                 :producer,
                 :payload,
                 :build_root,
                 :seed
               ] ++
                 @source_keys ++
                 @environment_keys ++
                 @producer_keys ++ @payload_keys ++ @seed_keys ++ @seed_optional_keys)
              |> Enum.uniq()
              |> Map.new(&{Atom.to_string(&1), &1})

  @doc """
  Build a manifest from caller fields, filling host/pid/created_at when absent.

  Nested maps may use atom or string keys; unknown keys are dropped.
  """
  @spec new(map()) :: t()
  def new(fields) when is_map(fields) do
    fields = atomize(fields)
    defaults = %__MODULE__{}

    %__MODULE__{
      schema: Map.get(fields, :schema, Layout.schema_version()),
      kind: Map.get(fields, :kind),
      key: Map.get(fields, :key),
      source: section(fields, :source, @source_keys, defaults.source),
      environment: section(fields, :environment, @environment_keys, defaults.environment),
      producer:
        fields
        |> section(:producer, @producer_keys, defaults.producer)
        |> fill_producer(),
      payload: section(fields, :payload, @payload_keys, defaults.payload),
      build_root: Map.get(fields, :build_root),
      seed: optional_section(fields, :seed, @seed_keys ++ @seed_optional_keys)
    }
  end

  @doc "Encode as JSON (string keys)."
  @spec encode(t()) :: String.t()
  def encode(%__MODULE__{} = manifest) do
    manifest |> Map.from_struct() |> JSON.encode!()
  end

  @doc "Decode JSON into a validated manifest."
  @spec decode(String.t()) :: {:ok, t()} | {:error, term()}
  def decode(json) when is_binary(json) do
    case JSON.decode(json) do
      {:ok, map} when is_map(map) -> map |> new() |> validate()
      {:ok, other} -> {:error, {:not_an_object, other}}
      {:error, reason} -> {:error, {:json, reason}}
    end
  end

  @doc """
  Validate structure and content. Rejects: unknown schema, missing fields,
  malformed kind/key, unknown context or trust level, `..` in any string,
  absolute paths in kind/key, strings above 4 KiB, negative counters.
  """
  @spec validate(t()) :: {:ok, t()} | {:error, term()}
  def validate(%__MODULE__{} = m) do
    with :ok <- check(m.schema == Layout.schema_version(), {:unknown_schema, m.schema}),
         :ok <- Layout.validate_ref(m.kind, m.key),
         :ok <- strings_present(m.source, @source_keys, :source),
         :ok <- strings_present(m.environment, @environment_keys, :environment),
         :ok <- strings_present(m.producer, @producer_keys, :producer),
         :ok <- check(m.producer.context in @contexts, {:unknown_context, m.producer.context}),
         :ok <-
           check(
             Trust.valid?(m.producer.validation_level),
             {:unknown_validation_level, m.producer.validation_level}
           ),
         :ok <- check(hex64?(m.payload.checksum), {:invalid_checksum, m.payload.checksum}),
         :ok <- non_neg(m.payload.logical_bytes, [:payload, :logical_bytes]),
         :ok <- non_neg(m.payload.file_count, [:payload, :file_count]),
         :ok <- optional_string(m.build_root, :build_root),
         :ok <- optional_seed(m.seed),
         :ok <- scan_strings(Map.from_struct(m), []) do
      {:ok, m}
    end
  end

  def validate(other), do: {:error, {:not_a_manifest, other}}

  @doc "Convert a manifest to a plain map with atom keys."
  @spec to_map(t()) :: map()
  def to_map(%__MODULE__{} = m), do: Map.from_struct(m)

  @doc "This machine's hostname, as recorded in `producer.host`."
  @spec host() :: String.t()
  def host do
    {:ok, name} = :inet.gethostname()
    List.to_string(name)
  end

  # ── internals ──────────────────────────────────────────────────────────────

  defp check(true, _), do: :ok
  defp check(false, reason), do: {:error, reason}

  defp hex64?(value), do: is_binary(value) and Regex.match?(~r/^[a-f0-9]{64}$/, value)

  defp non_neg(v, _path) when is_integer(v) and v >= 0, do: :ok
  defp non_neg(v, path), do: {:error, {:invalid_integer, path, v}}

  defp optional_string(nil, _name), do: :ok
  defp optional_string(value, _name) when is_binary(value) and value != "", do: :ok
  defp optional_string(value, name), do: {:error, {:invalid_string, name, value}}

  defp optional_seed(nil), do: :ok

  defp optional_seed(seed) when is_map(seed) do
    with :ok <- strings_present(seed, @seed_keys, :seed) do
      optional_string(Map.get(seed, :fingerprint_version), :fingerprint_version)
    end
  end

  defp optional_seed(other), do: {:error, {:invalid_seed, other}}

  defp strings_present(map, keys, section) do
    Enum.reduce_while(keys, :ok, fn key, :ok ->
      case Map.get(map, key) do
        value when is_binary(value) and value != "" -> {:cont, :ok}
        _ -> {:halt, {:error, {:missing, [section, key]}}}
      end
    end)
  end

  defp scan_strings(map, path) when is_map(map) do
    Enum.reduce_while(map, :ok, fn {k, v}, :ok ->
      case scan_strings(v, [k | path]) do
        :ok -> {:cont, :ok}
        error -> {:halt, error}
      end
    end)
  end

  defp scan_strings(value, path) when is_binary(value) do
    cond do
      byte_size(value) > @max_string_bytes ->
        {:error, {:string_too_long, Enum.reverse(path), byte_size(value)}}

      String.contains?(value, "..") ->
        {:error, {:dotdot_forbidden, Enum.reverse(path)}}

      hd(path) in [:kind, :key] and String.starts_with?(value, "/") ->
        {:error, {:absolute_path_forbidden, Enum.reverse(path)}}

      true ->
        :ok
    end
  end

  defp scan_strings(_other, _path), do: :ok

  defp section(fields, name, keys, defaults) do
    given = fields |> Map.get(name, %{}) |> atomize()
    Map.new(keys, fn key -> {key, Map.get(given, key, Map.get(defaults, key))} end)
  end

  defp optional_section(fields, name, keys) do
    case Map.get(fields, name) do
      nil -> nil
      given when is_map(given) -> given |> atomize() |> Map.take(keys)
      other -> other
    end
  end

  defp fill_producer(producer) do
    producer
    |> put_default(:host, &host/0)
    |> put_default(:pid, &System.pid/0)
    |> put_default(:created_at, fn -> DateTime.to_iso8601(DateTime.utc_now()) end)
  end

  defp put_default(map, key, fun) do
    case Map.get(map, key) do
      value when is_binary(value) and value != "" -> map
      _ -> Map.put(map, key, fun.())
    end
  end

  defp atomize(map) when is_map(map) do
    Map.new(map, fn
      {k, v} when is_binary(k) -> {Map.get(@known_keys, k, k), v}
      {k, v} -> {k, v}
    end)
  end

  defp atomize(_other), do: %{}
end
