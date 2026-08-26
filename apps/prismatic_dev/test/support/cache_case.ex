defmodule Prismatic.Dev.CacheCase do
  @moduledoc """
  ExUnit case template for cache tests.

  Points `PRISMATIC_CACHE_ROOT` at the test's `@tag :tmp_dir` directory so the
  real `~/.cache` is never touched, and provides fixture helpers. Cache tests
  run `async: false` because the env var is process-global.
  """

  use ExUnit.CaseTemplate

  using do
    quote do
      import Prismatic.Dev.CacheCase
      @moduletag :tmp_dir
    end
  end

  setup %{tmp_dir: tmp_dir} do
    root = Path.join(tmp_dir, "cache-root")
    previous = System.get_env("PRISMATIC_CACHE_ROOT")
    System.put_env("PRISMATIC_CACHE_ROOT", root)

    on_exit(fn ->
      case previous do
        nil -> System.delete_env("PRISMATIC_CACHE_ROOT")
        value -> System.put_env("PRISMATIC_CACHE_ROOT", value)
      end
    end)

    {:ok, cache_root: root}
  end

  @doc "A valid 64-hex key derived deterministically from `seed`."
  @spec key(term()) :: String.t()
  def key(seed) do
    :crypto.hash(:sha256, :erlang.term_to_binary(seed)) |> Base.encode16(case: :lower)
  end

  @doc "Create a small source tree under `base/name` and return its path."
  @spec fixture_tree(Path.t(), String.t(), map()) :: Path.t()
  def fixture_tree(base, name, files \\ %{"a.txt" => "alpha", "sub/b.bin" => <<0, 1, 2>>}) do
    dir = Path.join(base, name)
    File.mkdir_p!(dir)

    Enum.each(files, fn {rel, content} ->
      path = Path.join(dir, rel)
      File.mkdir_p!(Path.dirname(path))
      File.write!(path, content)
    end)

    dir
  end

  @doc "Manifest fields acceptable to `Store.publish/4`."
  @spec fields(keyword()) :: map()
  def fields(overrides \\ []) do
    %{
      source: %{repository: "prismatic-platform", base_sha: "abc123", tree: "def456"},
      environment: %{
        mix_env: "test",
        toolchain_fingerprint: key(:toolchain),
        dependency_fingerprint: key(:deps),
        compile_config_fingerprint: key(:config)
      },
      producer: %{
        context: Keyword.get(overrides, :context, "local"),
        validation_level: Keyword.get(overrides, :level, "LOCAL_UNVERIFIED")
      }
    }
  end

  @doc "Spawn a long-lived OS process and return its pid string plus a closer."
  @spec spawn_sleeper() :: {String.t(), (-> :ok)}
  def spawn_sleeper do
    port =
      Port.open({:spawn_executable, System.find_executable("sleep")}, [
        :binary,
        :exit_status,
        args: ["300"]
      ])

    {:os_pid, os_pid} = Port.info(port, :os_pid)

    closer = fn ->
      _ = System.cmd("kill", ["-9", Integer.to_string(os_pid)], stderr_to_stdout: true)
      :ok
    end

    {Integer.to_string(os_pid), closer}
  end

  @doc "A pid string that is certainly not alive."
  @spec dead_pid() :: String.t()
  def dead_pid do
    # Spawn and reap a short process; its pid is free afterwards.
    {out, 0} = System.cmd("sh", ["-c", "sh -c 'echo $$' ; true"])
    String.trim(out)
  end

  @doc "Write an owner.json into `dir` with the given pid and host."
  @spec write_owner!(Path.t(), String.t(), String.t() | nil) :: :ok
  def write_owner!(dir, pid, host \\ nil) do
    File.mkdir_p!(dir)

    owner = %{
      pid: pid,
      host: host || Prismatic.Dev.Cache.Lock.this_host(),
      started_at: DateTime.to_iso8601(DateTime.utc_now()),
      key: nil
    }

    File.write!(Path.join(dir, "owner.json"), JSON.encode!(owner))
  end
end
