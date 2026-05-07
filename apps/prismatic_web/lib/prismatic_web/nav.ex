# DOCS:EXEMPT - moduledoc covers all public functions
defmodule PrismaticWeb.Nav do
  @moduledoc """
  Cross-`live_session` navigation helper.

  Phoenix LiveView only allows `<.link navigate>` (soft socket transition)
  between routes that share the same `live_session`. A `navigate=` to a
  different session triggers the runtime warning *"navigate event ... failed
  because you are redirecting across live_sessions. A full page reload will
  be performed instead"* and forces a hard reload anyway.

  This module owns a compile-time `path -> live_session` map and exposes
  `smart_link/1`, which emits `<.link navigate>` when source and target share
  a session, and `<.link href>` (clean full-page navigation, no warning)
  otherwise.

  Doctrine compliance:

    * **ZERO** — no `String.to_atom/1` on user input. The map is hand-curated
      and resolved at compile-time.
    * **NMND** — no fallback "best guess" navigation. Unknown paths default
      to `href` (the safe option).

  ## Usage

      # In a LiveView mounted under live_session :landing
      <Nav.smart_link to="/blog" from={:landing}>Blog</Nav.smart_link>

      # In a shared component that doesn't know its source session, pass
      # the assign that an `on_mount` hook sets:
      <Nav.smart_link to={path} from={@__live_session__}>...</Nav.smart_link>

  When `from == nil` or unknown, `smart_link` falls back to `href` (full reload).
  """
  use Phoenix.Component

  # Exact-path → live_session map. Keep alphabetised within each block.
  # Source: apps/prismatic_web/lib/prismatic_web/router.ex
  # (10 live_sessions verified 2026-05-07).
  @exact_paths %{
    # :landing — public marketing layout (root_layout :landing)
    "/" => :landing,
    "/cases" => :landing,
    "/catch" => :landing,
    "/contact" => :landing,
    "/corporate-dd" => :landing,
    "/decisions" => :landing,
    "/executive" => :landing,
    "/hr-screening" => :landing,
    "/labs" => :landing,
    "/landing-enhanced" => :landing,
    "/osint-dossier" => :landing,

    # :platform_pages — full-platform navbar (root_layout :root)
    "/blog" => :platform_pages,
    "/commands" => :platform_pages,
    "/developers" => :platform_pages,
    "/glossary" => :platform_pages,
    "/plugin-kit" => :platform_pages,
    "/sdk" => :platform_pages,
    "/security" => :platform_pages,

    # :cer_public — CER module (public, app layout)
    "/cer" => :cer_public,

    # :public_tools — public investigation tool
    "/investigate" => :public_tools,

    # :osint_public — OSINT public surface
    "/osint/demo" => :osint_public,
    "/osint/public/email" => :osint_public,
    "/osint/tools" => :osint_public
  }

  # Prefix → live_session map. First match wins; order matters.
  @prefix_paths [
    {"/hub/", :hub},
    {"/admin/", :hub},
    {"/monitoring/", :monitoring},
    {"/dev/", :dev_tools},
    {"/blog/", :platform_pages},
    {"/glossary/", :platform_pages},
    {"/labs/", :landing},
    {"/cases/", :landing},
    {"/executive/", :landing},
    {"/cer/", :cer_public},
    {"/osint/public/", :osint_public},
    {"/osint/tools/", :osint_public},
    {"/cfo-demo/", :cfo_demo},
    {"/demo/", :demo}
  ]

  @doc """
  Returns the live_session atom for `path`, or `nil` if the path is unknown
  or is a controller (non-LiveView) route such as `/swaggerui`, `/api/...`.

  Unknown paths return `nil` so `smart_link/1` falls back to `href`.
  """
  @spec session_for(String.t()) :: atom() | nil
  def session_for(path) when is_binary(path) do
    # Strip query string + fragment before lookup.
    [base | _] = String.split(path, ["?", "#"], parts: 2)

    case Map.fetch(@exact_paths, base) do
      {:ok, session} -> session
      :error -> match_prefix(base)
    end
  end

  def session_for(_), do: nil

  @spec match_prefix(String.t()) :: atom() | nil
  defp match_prefix(base) do
    Enum.find_value(@prefix_paths, fn {prefix, session} ->
      if String.starts_with?(base, prefix), do: session
    end)
  end

  @doc """
  Returns `true` if `path` lives in the same live_session as `from`.

  Returns `false` if either side is `nil` or unknown — that triggers `href`
  fallback in `smart_link/1`, which is the safe choice.
  """
  @spec same_session?(atom() | nil, String.t()) :: boolean()
  def same_session?(nil, _path), do: false
  def same_session?(_from, path) when not is_binary(path), do: false

  def same_session?(from, path) do
    case session_for(path) do
      nil -> false
      target -> target == from
    end
  end

  @doc """
  Returns `true` if `path` is an external URL (http://, https://, mailto:, tel:),
  in which case `smart_link/1` always emits a plain `<a href>` (the LiveView
  `<.link>` component would otherwise drop the leading scheme).
  """
  @spec external?(String.t()) :: boolean()
  def external?(path) when is_binary(path) do
    String.starts_with?(path, ["http://", "https://", "mailto:", "tel:", "//"])
  end

  def external?(_), do: false

  @doc """
  Returns `true` if `path` is an in-page anchor (`#foo`).
  """
  @spec anchor?(String.t()) :: boolean()
  def anchor?(path) when is_binary(path), do: String.starts_with?(path, "#")
  def anchor?(_), do: false

  attr :navigate, :string,
    default: nil,
    doc: "Internal LiveView path. Auto-downgraded to href when cross-session."

  attr :href, :string, default: nil, doc: "Always emits a plain <a href> (full reload)."
  attr :patch, :string, default: nil, doc: "Within-LiveView patch (no session change)."

  attr :from, :atom,
    default: nil,
    doc: "Current live_session atom. When same as target → emits navigate; else href."

  attr :class, :any, default: nil
  attr :replace, :boolean, default: false
  attr :method, :string, default: nil

  attr :rest, :global, include: ~w(id title data-test data-test-number aria-label aria-labelledby
                aria-current rel target role tabindex phx-click phx-value-id
                download)

  slot :inner_block, required: true

  @doc """
  Drop-in replacement for `Phoenix.Component.link/1` with cross-session safety.

  Behaviour matrix:

    * `patch=...`           → `<.link patch>` (unchanged).
    * `href=...`            → `<.link href>` or `<a href>` for external (unchanged).
    * `navigate=` + same session → `<.link navigate>` (SPA transition, unchanged).
    * `navigate=` + cross session → `<.link href>` (clean full reload, no warning).
    * `navigate=` + external URL  → `<a href>`.
    * `navigate=` + in-page anchor → `<a href>`.

  Pass `from={@live_session}` so the helper knows the source session.
  """
  @spec smart_link(map()) :: Phoenix.LiveView.Rendered.t()
  def smart_link(assigns) do
    {target, mode} = resolve_link(assigns)

    assigns =
      assigns
      |> assign(:__target__, target)
      |> assign(:__mode__, mode)

    ~H"""
    <%= case @__mode__ do %>
      <% :patch -> %>
        <.link patch={@__target__} class={@class} replace={@replace} {@rest}>
          {render_slot(@inner_block)}
        </.link>
      <% :anchor -> %>
        <a href={@__target__} class={@class} {@rest}>{render_slot(@inner_block)}</a>
      <% :external -> %>
        <a href={@__target__} class={@class} {@rest}>{render_slot(@inner_block)}</a>
      <% :navigate -> %>
        <.link navigate={@__target__} class={@class} replace={@replace} {@rest}>
          {render_slot(@inner_block)}
        </.link>
      <% :href -> %>
        <.link href={@__target__} class={@class} method={@method} {@rest}>
          {render_slot(@inner_block)}
        </.link>
    <% end %>
    """
  end

  # Pick target + mode from whichever attr was set.
  @spec resolve_link(map()) :: {String.t(), :patch | :anchor | :external | :navigate | :href}
  defp resolve_link(%{patch: p}) when is_binary(p), do: {p, :patch}

  defp resolve_link(%{href: h}) when is_binary(h) do
    cond do
      anchor?(h) -> {h, :anchor}
      external?(h) -> {h, :external}
      true -> {h, :href}
    end
  end

  defp resolve_link(%{navigate: n} = assigns) when is_binary(n) do
    cond do
      anchor?(n) -> {n, :anchor}
      external?(n) -> {n, :external}
      same_session?(Map.get(assigns, :from), n) -> {n, :navigate}
      true -> {n, :href}
    end
  end

  defp resolve_link(_), do: raise(ArgumentError, "smart_link/1 requires one of :navigate, :href, or :patch")

  @doc """
  Returns the static `path → session` map for tests and tooling.
  """
  @spec path_sessions() :: %{String.t() => atom()}
  def path_sessions, do: @exact_paths

  @doc """
  Returns the static `prefix → session` list for tests and tooling.
  """
  @spec prefix_sessions() :: [{String.t(), atom()}]
  def prefix_sessions, do: @prefix_paths
end
