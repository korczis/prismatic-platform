defmodule Prismatic.Dev.Cache.Lock do
  @moduledoc """
  Key-scoped advisory locks backed by atomic directory creation.

  `locks/<kind>-<key>/` is created with `File.mkdir/1`; `EEXIST` means the
  lock is held. `owner.json` inside records pid, host, start time and the key
  so that a dead owner can be detected.

  Stale detection is deliberately narrow: a lock is stale only when the owner
  host is this host AND its pid is no longer alive (`kill -0` fails). Age
  alone never justifies a takeover unless the caller passes
  `force_stale_after_ms` explicitly. There is never a global lock.
  """

  require Logger

  alias Prismatic.Dev.Cache.Layout

  @owner_file "owner.json"
  @poll_ms 50
  @default_timeout_ms 30_000
  # A lock dir without owner.json (crashed between mkdir and write) counts as
  # stale only after this grace period.
  @ownerless_grace_ms 10_000

  @typedoc "A held lock handle."
  @type t :: %{dir: Path.t(), kind: String.t(), key: String.t()}

  @typedoc "Owner record."
  @type owner :: %{
          pid: String.t(),
          host: String.t(),
          started_at: String.t(),
          key: String.t() | nil
        }

  @doc """
  Acquire the lock for `{kind, key}`, polling until `timeout_ms` (default
  30 s). Options: `timeout_ms`, `force_stale_after_ms`.

  Returns `{:error, :timeout}` when the lock stays held by a live owner.
  """
  @spec acquire(String.t(), String.t(), keyword()) :: {:ok, t()} | {:error, term()}
  def acquire(kind, key, opts \\ []) do
    with :ok <- Layout.validate_ref(kind, key),
         :ok <- File.mkdir_p(Layout.locks_dir()) do
      timeout = Keyword.get(opts, :timeout_ms, @default_timeout_ms)
      deadline = System.monotonic_time(:millisecond) + timeout
      dir = Layout.lock_dir(kind, key)
      try_acquire(%{dir: dir, kind: kind, key: key}, deadline, opts)
    end
  end

  @doc "Release a held lock. Idempotent."
  @spec release(t()) :: :ok
  def release(%{dir: dir}) do
    _ = File.rm_rf(dir)
    :ok
  end

  @doc """
  Run `fun` while holding the lock, always releasing afterwards.
  """
  @spec with_lock(String.t(), String.t(), keyword(), (-> result)) ::
          {:ok, result} | {:error, term()}
        when result: term()
  def with_lock(kind, key, opts, fun) when is_function(fun, 0) do
    case acquire(kind, key, opts) do
      {:ok, lock} ->
        try do
          {:ok, fun.()}
        after
          release(lock)
        end

      {:error, _} = error ->
        error
    end
  end

  @doc """
  Inspect a lock without taking it: `:free`, `{:held, owner}` or
  `{:stale, owner | nil}` (owner on this host is dead, or no owner record
  after the grace period).
  """
  @spec status(String.t(), String.t()) :: :free | {:held, owner()} | {:stale, owner() | nil}
  def status(kind, key), do: dir_status(Layout.lock_dir(kind, key), nil)

  @doc "Whether the lock is currently held by a live owner."
  @spec held?(String.t(), String.t()) :: boolean()
  def held?(kind, key), do: match?({:held, _}, status(kind, key))

  @cross_host_stale_after_ms 24 * 60 * 60 * 1000

  @doc """
  Like `held?/2`, for GC and Doctor: an owner on ANOTHER host cannot be probed
  with `kill -0`, so without this a lock left behind by a decommissioned
  machine would pin its artifact forever. Such owners are treated as stale
  after #{div(@cross_host_stale_after_ms, 3_600_000)} h; same-host owners are
  still judged by pid liveness alone.
  """
  @spec held_for_gc?(String.t(), String.t()) :: boolean()
  def held_for_gc?(kind, key) do
    dir = Layout.lock_dir(kind, key)

    case read_owner(dir) do
      {:ok, %{host: host}} when host != nil ->
        if host == this_host(),
          do: match?({:held, _}, dir_status(dir, nil)),
          else: match?({:held, _}, dir_status(dir, @cross_host_stale_after_ms))

      _ ->
        match?({:held, _}, dir_status(dir, nil))
    end
  end

  @doc "Write an owner record into `dir` (also used for tmp staging dirs)."
  @spec write_owner(Path.t(), String.t() | nil) :: :ok | {:error, File.posix()}
  def write_owner(dir, key) do
    owner = %{
      pid: System.pid(),
      host: this_host(),
      started_at: DateTime.to_iso8601(DateTime.utc_now()),
      key: key
    }

    File.write(Path.join(dir, @owner_file), JSON.encode!(owner))
  end

  @doc "Read the owner record from `dir`, if present and well-formed."
  @spec read_owner(Path.t()) :: {:ok, owner()} | :none
  def read_owner(dir) do
    with {:ok, json} <- File.read(Path.join(dir, @owner_file)),
         {:ok, %{"pid" => pid, "host" => host} = map} when is_binary(pid) and is_binary(host) <-
           JSON.decode(json) do
      {:ok,
       %{
         pid: pid,
         host: host,
         started_at: Map.get(map, "started_at", ""),
         key: Map.get(map, "key")
       }}
    else
      _ -> :none
    end
  end

  @doc """
  Whether an owner record points at a live process. Owners on other hosts are
  always considered alive (we cannot check them).
  """
  @spec owner_alive?(owner()) :: boolean()
  def owner_alive?(%{host: host, pid: pid}) do
    if host == this_host(), do: pid_alive?(pid), else: true
  end

  @doc "Whether an OS pid on this host is alive (`kill -0`)."
  @spec pid_alive?(String.t()) :: boolean()
  def pid_alive?(pid) when is_binary(pid) do
    if Regex.match?(~r/^\d+$/, pid) do
      case System.cmd("kill", ["-0", pid], stderr_to_stdout: true) do
        {_, 0} -> true
        {_, _} -> false
      end
    else
      false
    end
  end

  @doc "Hostname used in owner records."
  @spec this_host() :: String.t()
  def this_host do
    {:ok, name} = :inet.gethostname()
    List.to_string(name)
  end

  @doc """
  Classify an arbitrary owner-bearing directory (lock dir or tmp staging dir)
  as `:free` (absent), `{:held, owner}` or `{:stale, owner | nil}`.
  `force_stale_after_ms` treats any owner older than that as stale.
  """
  @spec dir_status(Path.t(), non_neg_integer() | nil) ::
          :free | {:held, owner()} | {:stale, owner() | nil}
  def dir_status(dir, force_stale_after_ms) do
    if File.dir?(dir), do: owner_status(dir, force_stale_after_ms), else: :free
  end

  defp owner_status(dir, force_stale_after_ms) do
    case read_owner(dir) do
      {:ok, owner} ->
        cond do
          not owner_alive?(owner) -> {:stale, owner}
          forced_stale?(owner, force_stale_after_ms) -> {:stale, owner}
          true -> {:held, owner}
        end

      :none ->
        if dir_age_ms(dir) > @ownerless_grace_ms, do: {:stale, nil}, else: {:held, unknown()}
    end
  end

  @doc "Age of a directory in milliseconds, from its mtime; 0 when unreadable."
  @spec dir_age_ms(Path.t()) :: non_neg_integer()
  def dir_age_ms(dir) do
    case File.stat(dir, time: :posix) do
      {:ok, %File.Stat{mtime: mtime}} -> max(System.os_time(:millisecond) - mtime * 1000, 0)
      {:error, _} -> 0
    end
  end

  # ── internals ──────────────────────────────────────────────────────────────

  defp try_acquire(lock, deadline, opts) do
    case File.mkdir(lock.dir) do
      :ok ->
        case write_owner(lock.dir, lock.key) do
          :ok -> {:ok, lock}
          {:error, posix} -> {:error, {:owner_write, posix}}
        end

      {:error, :eexist} ->
        contend(lock, deadline, opts)

      {:error, posix} ->
        {:error, {:mkdir, posix}}
    end
  end

  defp contend(lock, deadline, opts) do
    case dir_status(lock.dir, Keyword.get(opts, :force_stale_after_ms)) do
      {:stale, owner} ->
        Logger.warning(
          "cache lock takeover #{lock.kind}/#{lock.key}: stale owner #{inspect(owner)}"
        )

        _ = File.rm_rf(lock.dir)
        try_acquire(lock, deadline, opts)

      _held_or_free ->
        if System.monotonic_time(:millisecond) >= deadline do
          {:error, :timeout}
        else
          Process.sleep(@poll_ms)
          try_acquire(lock, deadline, opts)
        end
    end
  end

  defp forced_stale?(_owner, nil), do: false

  defp forced_stale?(%{started_at: started_at}, max_ms) do
    case DateTime.from_iso8601(started_at) do
      {:ok, dt, _} -> DateTime.diff(DateTime.utc_now(), dt, :millisecond) > max_ms
      _ -> false
    end
  end

  defp unknown, do: %{pid: "?", host: "?", started_at: "", key: nil}
end
