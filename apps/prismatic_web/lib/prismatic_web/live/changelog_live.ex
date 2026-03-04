defmodule PrismaticWeb.ChangelogLive do
  @moduledoc """
  Renders the platform CHANGELOG.md as a styled page.

  Route: /hub/changelog
  """

  use PrismaticWeb, :live_view

  @changelog_path Path.join([__DIR__, "..", "..", "..", "..", "..", "..", "CHANGELOG.md"])
  @external_resource @changelog_path

  @impl true
  def mount(_params, _session, socket) do
    {entries, raw_content} = load_changelog()

    socket =
      socket
      |> assign(:page_title, "Changelog")
      |> assign(:entries, entries)
      |> assign(:raw_content, raw_content)
      |> assign(:current_version, Prismatic.Version.current())

    {:ok, socket}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="max-w-4xl mx-auto px-4 py-8">
      <%!-- Header --%>
      <div class="mb-8">
        <div class="flex items-center justify-between">
          <div>
            <h1 class="text-3xl font-bold text-white">Changelog</h1>
            <p class="mt-2 text-gray-400">
              All notable changes to the Prismatic Platform.
            </p>
          </div>
          <span class="inline-flex items-center px-3 py-1.5 text-sm font-semibold text-emerald-400 bg-emerald-900/20 rounded-full border border-emerald-500/20">
            Current: v{@current_version}
          </span>
        </div>
        <div class="mt-4 flex items-center gap-4 text-sm text-gray-500">
          <span>
            Format:
            <a
              href="https://keepachangelog.com/en/1.0.0/"
              target="_blank"
              rel="noopener noreferrer"
              class="text-indigo-400 hover:text-indigo-300"
            >
              Keep a Changelog
            </a>
          </span>
          <span>|</span>
          <span>
            Versioning:
            <a
              href="https://semver.org/spec/v2.0.0.html"
              target="_blank"
              rel="noopener noreferrer"
              class="text-indigo-400 hover:text-indigo-300"
            >
              Semantic Versioning
            </a>
          </span>
          <span>|</span>
          <a
            href="/api/releases/changelog"
            class="text-indigo-400 hover:text-indigo-300"
          >
            Download raw
          </a>
        </div>
      </div>

      <%!-- Version entries --%>
      <div class="space-y-8">
        <%= for entry <- @entries do %>
          <div
            id={"version-#{entry.version}"}
            class="bg-gray-900/50 rounded-xl border border-gray-800 overflow-hidden"
          >
            <%!-- Version header --%>
            <div class="px-6 py-4 border-b border-gray-800 flex items-center justify-between">
              <div class="flex items-center gap-3">
                <h2 class="text-xl font-bold text-white">
                  v{entry.version}
                </h2>
                <%= if entry.version == @current_version do %>
                  <span class="inline-flex items-center px-2 py-0.5 text-xs font-medium text-emerald-400 bg-emerald-900/30 rounded-full border border-emerald-500/20">
                    current
                  </span>
                <% end %>
              </div>
              <span class="text-sm text-gray-500">{entry.date}</span>
            </div>

            <%!-- Sections --%>
            <div class="px-6 py-4 space-y-4">
              <%= for section <- entry.sections do %>
                <div>
                  <h3 class={"text-sm font-semibold uppercase tracking-wider mb-2 #{section_color(section.type)}"}>
                    {section.type}
                  </h3>
                  <div class="prose prose-invert prose-sm max-w-none text-gray-300">
                    {Phoenix.HTML.raw(section.html)}
                  </div>
                </div>
              <% end %>
            </div>
          </div>
        <% end %>
      </div>
    </div>
    """
  end

  # Parse CHANGELOG.md into structured entries
  defp load_changelog do
    case File.read(@changelog_path) do
      {:ok, content} ->
        entries = parse_changelog(content)
        {entries, content}

      {:error, _} ->
        {[], ""}
    end
  end

  defp parse_changelog(content) do
    content
    |> String.split(~r/^## /m)
    |> Enum.drop(1)
    |> Enum.map(&parse_entry/1)
    |> Enum.reject(&is_nil/1)
  end

  defp parse_entry(entry_text) do
    lines = String.split(entry_text, "\n", trim: false)
    first_line = List.first(lines) || ""

    case Regex.run(~r/^\[([^\]]+)\]\s*-\s*(.+)$/, first_line) do
      [_, version, date] ->
        body = lines |> Enum.drop(1) |> Enum.join("\n")
        sections = parse_sections(body)
        %{version: version, date: String.trim(date), sections: sections}

      _ ->
        nil
    end
  end

  defp parse_sections(body) do
    body
    |> String.split(~r/^### /m)
    |> Enum.drop(1)
    |> Enum.map(fn section_text ->
      lines = String.split(section_text, "\n", parts: 2)
      type = lines |> List.first() |> String.trim()
      content = lines |> Enum.at(1, "") |> String.trim()

      html =
        content
        |> markdown_to_html()

      %{type: type, html: html}
    end)
  end

  defp markdown_to_html(markdown) do
    markdown
    |> String.split("\n")
    |> Enum.map(&convert_line/1)
    |> Enum.join("\n")
  end

  defp convert_line("- **" <> rest) do
    case String.split(rest, "**", parts: 2) do
      [bold, tail] ->
        "<li><strong>#{escape(bold)}</strong>#{escape(String.trim_leading(tail, ": "))}</li>"

      _ ->
        "<li>#{escape(rest)}</li>"
    end
  end

  defp convert_line("- " <> rest), do: "<li>#{escape(rest)}</li>"

  defp convert_line("#### " <> rest),
    do: "<h4 class=\"text-white font-medium mt-3 mb-1\">#{escape(rest)}</h4>"

  defp convert_line(""), do: ""
  defp convert_line(line), do: "<p>#{escape(line)}</p>"

  defp escape(text) do
    text
    |> Phoenix.HTML.html_escape()
    |> Phoenix.HTML.safe_to_string()
  end

  defp section_color(type) do
    cond do
      String.starts_with?(type, "Added") -> "text-emerald-400"
      String.starts_with?(type, "Changed") -> "text-amber-400"
      String.starts_with?(type, "Fixed") -> "text-blue-400"
      String.starts_with?(type, "Removed") -> "text-red-400"
      String.starts_with?(type, "Deprecated") -> "text-orange-400"
      String.starts_with?(type, "Security") -> "text-rose-400"
      true -> "text-gray-400"
    end
  end
end
