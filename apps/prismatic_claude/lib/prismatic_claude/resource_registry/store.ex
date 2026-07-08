defmodule PrismaticClaude.ResourceRegistry.Store do
  @moduledoc """
  Behaviour and dispatcher for the ResourceRegistry persistent snapshot backend.

  The snapshot is a *rebuildable local cache*, never the source of truth. The backend is
  pluggable behind this behaviour so the persistence layer can evolve (DETS today;
  Mnesia/Memento or Cachex-with-disk later) without touching the registry or reconciler —
  they only ever call `Store.*`.

  The active adapter is configured via:

      config :prismatic_claude, PrismaticClaude.ResourceRegistry,
        store_adapter: PrismaticClaude.ResourceRegistry.Store.Dets

  and defaults to `#{inspect(__MODULE__)}.Dets` (zero-dependency, OTP-native, no Redis).

  Every callback fails soft: an unavailable backend returns a safe fallback so the
  registry keeps serving from ETS.
  """

  alias PrismaticClaude.ResourceRegistry.Fingerprint

  @default_adapter PrismaticClaude.ResourceRegistry.Store.Dets

  @callback init(keyword()) :: {:ok, :initialized | :rebuilt} | {:error, term()}
  @callback load_snapshot() :: {:ok, [map()]} | {:error, term()}
  @callback load_fingerprints() ::
              {:ok, %{optional(String.t()) => Fingerprint.t()}} | {:error, term()}
  @callback put_entry(map()) :: :ok | {:error, term()}
  @callback get_entry(String.t()) :: {:ok, map()} | {:error, :not_found}
  @callback put_fingerprint(Fingerprint.t()) :: :ok | {:error, term()}
  @callback get_fingerprint(String.t()) :: {:ok, Fingerprint.t()} | {:error, :not_found}
  @callback delete_path(String.t()) :: :ok
  @callback list_paths() :: {:ok, [String.t()]} | {:error, term()}
  @callback clear!() :: :ok
  @callback sync() :: :ok
  @callback close() :: :ok
  @callback stats() :: map()

  @doc "The configured store adapter module (defaults to the DETS backend)."
  @spec adapter() :: module()
  def adapter do
    :prismatic_claude
    |> Application.get_env(PrismaticClaude.ResourceRegistry, [])
    |> Keyword.get(:store_adapter, @default_adapter)
  end

  @spec init(keyword()) :: {:ok, :initialized | :rebuilt} | {:error, term()}
  def init(opts \\ []), do: adapter().init(opts)

  @spec load_snapshot() :: {:ok, [map()]} | {:error, term()}
  def load_snapshot, do: adapter().load_snapshot()

  @spec load_fingerprints() ::
          {:ok, %{optional(String.t()) => Fingerprint.t()}} | {:error, term()}
  def load_fingerprints, do: adapter().load_fingerprints()

  @spec put_entry(map()) :: :ok | {:error, term()}
  def put_entry(entry), do: adapter().put_entry(entry)

  @spec get_entry(String.t()) :: {:ok, map()} | {:error, :not_found}
  def get_entry(path), do: adapter().get_entry(path)

  @spec put_fingerprint(Fingerprint.t()) :: :ok | {:error, term()}
  def put_fingerprint(fingerprint), do: adapter().put_fingerprint(fingerprint)

  @spec get_fingerprint(String.t()) :: {:ok, Fingerprint.t()} | {:error, :not_found}
  def get_fingerprint(path), do: adapter().get_fingerprint(path)

  @spec delete_path(String.t()) :: :ok
  def delete_path(path), do: adapter().delete_path(path)

  @spec list_paths() :: {:ok, [String.t()]} | {:error, term()}
  def list_paths, do: adapter().list_paths()

  @spec clear!() :: :ok
  def clear!, do: adapter().clear!()

  @spec sync() :: :ok
  def sync, do: adapter().sync()

  @spec close() :: :ok
  def close, do: adapter().close()

  @spec stats() :: map()
  def stats, do: adapter().stats()
end
