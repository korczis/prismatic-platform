defmodule PrismaticWeb.Plugs.AssetPathResolver do
  @moduledoc """
  Resolves asset path conflicts where LiveView routes conflict with static asset serving.

  Problem: Routes like `/perimeter/assets` conflict with browser requests for
  `/perimeter/assets/app.tailwind.css` when CSS is requested relative to the current path.

  Solution: Redirect any requests for static assets (CSS, JS, etc.) from scoped paths
  to the correct `/assets/*` path.
  """

  import Phoenix.Controller, only: [redirect: 2]

  @asset_extensions ~w(.css .js .map .woff .woff2 .ttf .eot .svg .png .jpg .jpeg .gif .ico)

  def init(options), do: options

  def call(conn, _opts) do
    case extract_asset_path(conn.request_path) do
      nil -> conn
      asset_path -> redirect(conn, to: asset_path)
    end
  end

  defp extract_asset_path(path) do
    # Handle paths like /perimeter/assets/app.tailwind.css → /assets/app.tailwind.css
    case String.split(path, "/", trim: true) do
      [_scope, "assets" | asset_parts] ->
        if has_asset_extension?(List.last(asset_parts)) do
          "/assets/" <> Enum.join(asset_parts, "/")
        end

      _ ->
        nil
    end
  end

  defp has_asset_extension?(nil), do: false

  defp has_asset_extension?(filename) when is_binary(filename) do
    @asset_extensions
    |> Enum.any?(&String.ends_with?(String.downcase(filename), &1))
  end
end
