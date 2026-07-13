defmodule Prismatic.DocsPortal do
  @moduledoc """
  Runtime configuration guard for the ExDoc developer documentation portal.

  Mirrors `Prismatic.Demo`'s boolean-flag shape: a thin, side-effect-free
  reader over `Application.get_env/3`, backed by `config :prismatic,
  :docs_portal, ...` set at boot in `config/runtime.exs`. Nothing in this
  module captures a runtime value at compile time, so tests can override
  behaviour with `Application.put_env/3` without recompiling.

  ## Architecture

  - `enabled?/0` — master switch. When `false`, `PrismaticWeb.Plugs.ExDocStatic`
    must 404 every request instead of serving or redirecting.
  - `require_auth?/0` — whether an authenticated (non-guest) session is
    required to view the portal. Defaults to `true` (secure by default).
  - `web_path/0` — the URL prefix the portal is mounted at (default `"/docs"`).
    Validated on every read; see "Path validation" below.

  ## Configuration

      config :prismatic, :docs_portal,
        enabled: true,
        require_auth: true,
        path: "/docs"

  Or via environment variables (see `config/runtime.exs`):

      PRISMATIC_DOCS_ENABLED=true
      PRISMATIC_DOCS_REQUIRE_AUTH=true
      PRISMATIC_DOCS_PATH=/docs

  ## Path validation

  `web_path/0` enforces the invariants required by the ADR
  (`.aiad/prompts/exdoc-docs-portal/ADR-2026-07-12-exdoc-docs-portal.md`) and
  mission prompt `05-phoenix-serving-and-basepath.prompt.md` §8.1:

    * must start with `/`,
    * must not end with `/` (the bare root `/` is itself forbidden as a docs
      mount point — it would shadow the entire application),
    * must not contain `..` (path traversal),
    * must not contain `?` or `#` (query string / fragment characters),
    * must not collide with a small set of known reserved top-level route
      prefixes (`/api`, `/admin`, `/hub`, ... — see `@reserved_prefixes`).

  Deliberate choice: **log + fall back to the default, do not raise.** This
  plug runs on every single request through the endpoint (it has to inspect
  `path_info` on all traffic to decide whether a request targets the docs
  mount), so a typo'd `PRISMATIC_DOCS_PATH` env var must not be able to crash
  the entire application. A malformed value is loud (an `error`-level log
  line, once per read) but degrades to the safe default rather than taking
  down unrelated routes — consistent with the platform's ZERO (Zero Error
  Runtime Operations) doctrine. This is intentionally different from a
  boot-time `raise`; the tradeoff is documented here for anyone reconsidering
  it.
  """

  require Logger

  @default_path "/docs"

  # Best-effort collision guard. `Prismatic.DocsPortal` lives below
  # `prismatic_web` in the umbrella dependency graph and cannot introspect
  # `PrismaticWeb.Router.routes/0` without a circular compile-time
  # dependency, so this is a hand-curated list of top-level prefixes known
  # to be in active use (see `apps/prismatic_web/lib/prismatic_web/router.ex`
  # top-level `scope` declarations), not an exhaustive route table.
  @reserved_prefixes ~w(
    /api /admin /hub /monitoring /system /demo /cfo-demo /swaggerui
    /webhooks /mcp /locale /login /logout /socket /live /assets /cases
  )

  @doc """
  Returns `true` if the documentation portal is enabled.

  Defaults to `false` (opt-in, secure by default in production).

  ## Examples

      iex> Prismatic.DocsPortal.enabled?()
      false
  """
  @spec enabled?() :: boolean()
  def enabled? do
    :prismatic
    |> Application.get_env(:docs_portal, %{})
    |> fetch_flag(:enabled, false)
  end

  @doc """
  Returns `true` if the documentation portal requires an authenticated
  (non-guest) session.

  Defaults to `true` (secure by default).

  ## Examples

      iex> Prismatic.DocsPortal.require_auth?()
      true
  """
  @spec require_auth?() :: boolean()
  def require_auth? do
    :prismatic
    |> Application.get_env(:docs_portal, %{})
    |> fetch_flag(:require_auth, true)
  end

  @doc """
  Returns the validated URL prefix the documentation portal is mounted at.

  Falls back to `#{inspect(@default_path)}` and logs an error if the
  configured value fails validation (see moduledoc "Path validation").

  ## Examples

      iex> Prismatic.DocsPortal.web_path()
      "/docs"
  """
  @spec web_path() :: String.t()
  def web_path do
    raw =
      :prismatic
      |> Application.get_env(:docs_portal, %{})
      |> fetch_value(:path, @default_path)

    case validate_path(raw) do
      {:ok, path} ->
        path

      {:error, reason} ->
        Logger.error(
          "[Prismatic.DocsPortal] invalid :docs_portal path #{inspect(raw)} (#{reason}); " <>
            "falling back to default #{inspect(@default_path)}"
        )

        @default_path
    end
  end

  @doc """
  Returns the raw, unvalidated `:docs_portal` configuration as a map.

  ## Examples

      iex> Prismatic.DocsPortal.config()
      %{enabled: false, require_auth: true, path: "/docs"}
  """
  @spec config() :: map()
  def config do
    raw = Application.get_env(:prismatic, :docs_portal, %{})

    normalized =
      case raw do
        map when is_map(map) -> map
        list when is_list(list) -> Map.new(list)
        _ -> %{}
      end

    normalized
    |> Map.put_new(:enabled, false)
    |> Map.put_new(:require_auth, true)
    |> Map.put_new(:path, @default_path)
  end

  # -- Internal helpers -------------------------------------------------

  @spec fetch_flag(map() | keyword(), atom(), boolean()) :: boolean()
  defp fetch_flag(config, key, default) do
    case fetch_value(config, key, default) do
      value when is_boolean(value) -> value
      _ -> default
    end
  end

  @spec fetch_value(map() | keyword(), atom(), term()) :: term()
  defp fetch_value(config, key, default) when is_map(config) do
    Map.get(config, key, default)
  end

  defp fetch_value(config, key, default) when is_list(config) do
    Keyword.get(config, key, default)
  end

  defp fetch_value(_config, _key, default), do: default

  @spec validate_path(term()) :: {:ok, String.t()} | {:error, String.t()}
  defp validate_path(path) when not is_binary(path) do
    {:error, "path must be a string, got #{inspect(path)}"}
  end

  defp validate_path(path) do
    cond do
      not String.starts_with?(path, "/") ->
        {:error, "must start with /"}

      path == "/" ->
        {:error, "root path / is forbidden as a docs mount point"}

      String.ends_with?(path, "/") ->
        {:error, "must not end with a trailing /"}

      String.contains?(path, "..") ->
        {:error, "must not contain .. (path traversal)"}

      String.contains?(path, ["?", "#"]) ->
        {:error, "must not contain query string or fragment characters"}

      reserved_collision?(path) ->
        {:error, "collides with a reserved application route prefix"}

      true ->
        {:ok, path}
    end
  end

  @spec reserved_collision?(String.t()) :: boolean()
  defp reserved_collision?(path) do
    Enum.any?(@reserved_prefixes, fn prefix ->
      path == prefix or String.starts_with?(path, prefix <> "/")
    end)
  end
end
