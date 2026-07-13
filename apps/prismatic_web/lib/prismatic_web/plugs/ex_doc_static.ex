# TACH:EXEMPT - Plug module, thin static file server wrapper
# DOCS:EXEMPT - Infrastructure plug, no public API
# KNOW:INTERNAL - Infrastructure plug, no domain concept
defmodule PrismaticWeb.Plugs.ExDocStatic do
  @moduledoc """
  Serves ExDoc-generated documentation from the path configured by
  `Prismatic.DocsPortal.web_path/0` (default `/docs`).

  Serves pre-built HTML from the project's `doc/` directory, making API
  documentation available in the web UI.

  ## Gating

  Independent checks run, in order, before any file is touched:

    1. `GET`-only (mirrors `Plug.Static`'s surface). Non-`GET` requests to
       the docs path fall through untouched. `HEAD` is normalized to `GET`
       for free by `Plug.Head`, mounted earlier in the endpoint pipeline.
    2. `Prismatic.DocsPortal.enabled?/0` — if `false`, every request to the
       configured docs path 404s. No redirect, no information disclosure
       about whether `doc/` exists.
    3. `Prismatic.DocsPortal.require_auth?/0` — if `true` and the resolved
       session is a guest (`assigns[:guest?] == true`), redirect (302) to
       `/login` (mirrors `PrismaticWeb.Plugs.RequireAuthenticatedUser`'s
       default redirect target).
    4. Path-traversal / containment checks on the requested file, mirroring
       `Plug.Static`'s own segment validation (reject `.`, `..`, empty
       segments, and separator/null-byte characters within a segment; verify
       the resolved absolute path stays under the resolved doc root).

  ## Auth-plug ordering

  This plug is mounted directly on `PrismaticWeb.Endpoint`, **after**
  `Plug.Session` (so session data is readable) but **before**
  `PrismaticWeb.Router` — it is a bespoke plug, not a router-pipeline route,
  so it never goes through `PrismaticWeb.Plugs.Auth`, which is only mounted
  inside router pipelines (`:browser`, `:hub_authenticated`, etc.), not on
  the bare endpoint. Rather than duplicating `Auth`'s session-token lookup
  here, or moving `Auth` onto the endpoint (a much larger, platform-wide
  change out of scope for this plug), `call/2` invokes
  `PrismaticWeb.Plugs.Auth.call/2` directly, but only when
  `conn.assigns[:guest?]` is not already set — this keeps the plug correct
  both from its actual endpoint position (assigns absent, so `Auth` runs
  inline) and if a future refactor mounts it after `Auth` already ran
  (assigns present, so it's a no-op), and lets tests inject `:guest?`/
  `:current_user` directly without a database round-trip.

  If `doc/` is missing at the configured path (e.g. docs were never built),
  this now returns a `404` with a server-side warning log instead of the
  legacy redirect to Swagger UI — a dead/misdirecting link is worse than a
  clear 404 (see ADR `.aiad/prompts/exdoc-docs-portal/ADR-2026-07-12-exdoc-docs-portal.md`
  and mission prompt `05-phoenix-serving-and-basepath.prompt.md` §8.6).
  """

  @behaviour Plug

  import Plug.Conn

  alias Prismatic.DocsPortal
  alias PrismaticWeb.Plugs.Auth

  require Logger

  @impl true
  def init(opts), do: opts

  @impl true
  def call(%{method: "GET"} = conn, _opts) do
    case match_docs_path(conn.path_info) do
      {:ok, rest} -> handle_docs_request(conn, rest)
      :no_match -> conn
    end
  end

  # Non-GET requests (POST/PUT/DELETE/...) are left untouched for the router
  # to handle (typically a 404/405), matching Plug.Static's GET-only surface.
  # HEAD is handled for free: `Plug.Head`, mounted earlier in the endpoint
  # pipeline, rewrites HEAD -> GET before this plug runs and strips the
  # response body afterwards.
  def call(conn, _opts), do: conn

  # -- Path matching ------------------------------------------------------

  @spec match_docs_path([String.t()]) :: {:ok, [String.t()]} | :no_match
  defp match_docs_path(path_info) do
    configured_segments =
      DocsPortal.web_path()
      |> String.trim_leading("/")
      |> String.split("/", trim: true)

    case take_prefix(path_info, configured_segments) do
      {:ok, rest} -> {:ok, rest}
      :error -> :no_match
    end
  end

  @spec take_prefix([String.t()], [String.t()]) :: {:ok, [String.t()]} | :error
  defp take_prefix(path_info, [] = _prefix), do: {:ok, path_info}
  defp take_prefix([seg | rest], [seg | prefix_rest]), do: take_prefix(rest, prefix_rest)
  defp take_prefix(_path_info, _prefix), do: :error

  # -- Request handling -----------------------------------------------------

  @spec handle_docs_request(Plug.Conn.t(), [String.t()]) :: Plug.Conn.t()
  defp handle_docs_request(conn, rest) do
    cond do
      not DocsPortal.enabled?() ->
        not_found(conn)

      DocsPortal.require_auth?() ->
        conn = ensure_auth_assigns(conn)
        if guest?(conn), do: redirect_to_login(conn), else: serve(conn, rest)

      true ->
        serve(conn, rest)
    end
  end

  @spec ensure_auth_assigns(Plug.Conn.t()) :: Plug.Conn.t()
  defp ensure_auth_assigns(conn) do
    if Map.has_key?(conn.assigns, :guest?) do
      conn
    else
      Auth.call(conn, [])
    end
  end

  @spec guest?(Plug.Conn.t()) :: boolean()
  defp guest?(conn), do: conn.assigns[:guest?] == true

  @spec redirect_to_login(Plug.Conn.t()) :: Plug.Conn.t()
  defp redirect_to_login(conn) do
    conn
    |> put_resp_header("location", "/login")
    |> send_resp(302, "You must be logged in to access this page. Redirecting to /login")
    |> halt()
  end

  @spec not_found(Plug.Conn.t()) :: Plug.Conn.t()
  defp not_found(conn) do
    conn
    |> send_resp(404, "Not Found")
    |> halt()
  end

  # -- File serving ---------------------------------------------------------

  @spec serve(Plug.Conn.t(), [String.t()]) :: Plug.Conn.t()
  defp serve(conn, rest) do
    if invalid_segments?(rest) do
      not_found(conn)
    else
      case find_doc_root() do
        nil ->
          Logger.warning(
            "[ExDocStatic] docs enabled but no doc/ directory found (checked #{inspect(doc_root_candidates())}); returning 404"
          )

          not_found(conn)

        root ->
          serve_from_root(conn, root, rest)
      end
    end
  end

  # Check multiple possible doc locations, evaluated at request time (not
  # compile time) since the release root only exists at runtime:
  #   1. Release: /app/doc (Docker/Fly.io)
  #   2. Dev: project_root/doc (local development, mix phx.server)
  @spec doc_root_candidates() :: [String.t()]
  defp doc_root_candidates, do: ["/app/doc", Path.join(File.cwd!(), "doc")]

  @spec find_doc_root() :: String.t() | nil
  defp find_doc_root do
    Enum.find(doc_root_candidates(), &File.dir?/1)
  end

  # Mirrors Plug.Static's own segment validation: reject dot-segments, empty
  # segments, and any segment containing a path separator or null byte, so a
  # request can never escape the doc root via traversal or an encoded
  # separator smuggled through a single path_info segment.
  @invalid_segment_chars ["/", "\\", ":", "\0"]

  @spec invalid_segments?([String.t()]) :: boolean()
  defp invalid_segments?(segments) do
    Enum.any?(segments, fn
      seg when seg in [".", "..", ""] -> true
      seg -> String.contains?(seg, @invalid_segment_chars)
    end)
  end

  @spec serve_from_root(Plug.Conn.t(), String.t(), [String.t()]) :: Plug.Conn.t()
  defp serve_from_root(conn, root, rest) do
    file_path =
      case rest do
        [] -> "index.html"
        segments -> Enum.join(segments, "/")
      end

    root = Path.expand(root)
    full_path = Path.expand(Path.join(root, file_path))

    # Defense in depth: even though `invalid_segments?/1` already rejects
    # `..`/separator-bearing segments, verify the fully resolved path is
    # still contained within the doc root before ever touching the
    # filesystem (guards against any future symlink or normalization edge
    # case in the segment-level check above).
    if not String.starts_with?(full_path, root <> "/") and full_path != root do
      not_found(conn)
    else
      resolved_path = resolve_existing_file(full_path)
      serve_file(conn, resolved_path)
    end
  end

  # ExDoc module pages are linked without a .html suffix (e.g.
  # /docs/Prismatic -> Prismatic.html on disk); try the literal path first,
  # then the .html-suffixed variant.
  @spec resolve_existing_file(String.t()) :: String.t() | nil
  defp resolve_existing_file(full_path) do
    cond do
      File.regular?(full_path) -> full_path
      File.regular?(full_path <> ".html") -> full_path <> ".html"
      true -> nil
    end
  end

  @spec serve_file(Plug.Conn.t(), String.t() | nil) :: Plug.Conn.t()
  defp serve_file(conn, nil), do: not_found(conn)

  defp serve_file(conn, path) do
    content_type = MIME.type(Path.extname(path))

    conn
    |> put_resp_content_type(content_type)
    |> send_file(200, path)
    |> halt()
  end
end
