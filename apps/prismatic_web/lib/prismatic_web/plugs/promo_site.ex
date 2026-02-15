defmodule PrismaticWeb.Plugs.PromoSite do
  @moduledoc """
  Serves the Zola-built promo site at `/promo/`.

  Handles directory index resolution (e.g., `/promo/capabilities/` serves
  `/promo/capabilities/index.html`) and serves static files with proper
  content types, gzip support, and caching headers.

  The promo site is built during Docker image creation with Zola and copied
  to `priv/static/promo/`. This plug intercepts all `/promo` requests and
  serves files directly, bypassing the Phoenix router.
  """

  @behaviour Plug

  import Plug.Conn

  require Logger

  @promo_prefix "/promo"

  @content_types %{
    ".html" => "text/html",
    ".css" => "text/css",
    ".js" => "application/javascript",
    ".json" => "application/json",
    ".xml" => "application/xml",
    ".svg" => "image/svg+xml",
    ".png" => "image/png",
    ".jpg" => "image/jpeg",
    ".jpeg" => "image/jpeg",
    ".gif" => "image/gif",
    ".ico" => "image/x-icon",
    ".woff" => "font/woff",
    ".woff2" => "font/woff2",
    ".ttf" => "font/ttf",
    ".eot" => "application/vnd.ms-fontobject",
    ".webp" => "image/webp",
    ".avif" => "image/avif",
    ".txt" => "text/plain",
    ".webmanifest" => "application/manifest+json",
    ".sitemap" => "application/xml"
  }

  @impl true
  def init(opts), do: opts

  @spec call(Plug.Conn.t(), term()) :: Plug.Conn.t()
  @impl true
  def call(%Plug.Conn{request_path: path} = conn, _opts) do
    if String.starts_with?(path, @promo_prefix) do
      serve_promo(conn, path)
    else
      conn
    end
  end

  defp serve_promo(conn, path) do
    relative_path = String.trim_leading(path, @promo_prefix)
    relative_path = if relative_path == "", do: "/", else: relative_path

    promo_root = promo_static_dir()

    case resolve_file(promo_root, relative_path) do
      {:ok, file_path} ->
        serve_file(conn, file_path)

      :not_found ->
        conn
    end
  end

  defp resolve_file(root, relative_path) do
    # Prevent path traversal
    if String.contains?(relative_path, "..") do
      :not_found
    else
      do_resolve_file(root, relative_path)
    end
  end

  defp do_resolve_file(root, relative_path) do
    full_path = Path.join(root, relative_path)

    cond do
      # Direct file match
      File.regular?(full_path) ->
        {:ok, full_path}

      # Directory with index.html
      File.dir?(full_path) ->
        index_path = Path.join(full_path, "index.html")

        if File.regular?(index_path) do
          {:ok, index_path}
        else
          :not_found
        end

      # Try appending .html (Zola clean URLs)
      File.regular?(full_path <> ".html") ->
        {:ok, full_path <> ".html"}

      # Path without trailing slash - try as directory
      not String.ends_with?(relative_path, "/") ->
        index_path = Path.join(full_path, "index.html")

        if File.regular?(index_path) do
          {:ok, index_path}
        else
          :not_found
        end

      true ->
        :not_found
    end
  end

  defp serve_file(conn, file_path) do
    ext = Path.extname(file_path) |> String.downcase()
    content_type = Map.get(@content_types, ext, "application/octet-stream")

    # Check for pre-compressed gzip version
    gzip_path = file_path <> ".gz"
    accepts_gzip = accepts_encoding?(conn, "gzip")

    {body, encoding} =
      if accepts_gzip and File.regular?(gzip_path) do
        {File.read!(gzip_path), "gzip"}
      else
        {File.read!(file_path), nil}
      end

    conn =
      conn
      |> put_resp_content_type(content_type)
      |> put_cache_headers(ext)

    conn =
      if encoding do
        put_resp_header(conn, "content-encoding", encoding)
      else
        conn
      end

    conn
    |> send_resp(200, body)
    |> halt()
  rescue
    e ->
      Logger.error("PromoSite: Error serving #{file_path}: #{inspect(e)}")
      conn
  end

  defp accepts_encoding?(conn, encoding) do
    case get_req_header(conn, "accept-encoding") do
      [accept | _] -> String.contains?(accept, encoding)
      _ -> false
    end
  end

  defp put_cache_headers(conn, ext) when ext in ~w(.html) do
    # HTML pages: short cache with revalidation
    put_resp_header(conn, "cache-control", "public, max-age=300, must-revalidate")
  end

  defp put_cache_headers(conn, _ext) do
    # Static assets: long cache
    put_resp_header(conn, "cache-control", "public, max-age=86400, must-revalidate")
  end

  defp promo_static_dir do
    Application.app_dir(:prismatic_web, "priv/static/promo")
  end
end
