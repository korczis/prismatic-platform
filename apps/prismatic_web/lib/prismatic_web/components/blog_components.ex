# PERF:STRING_CONCAT_OK — remaining `<>` in this file are pattern-match
# function heads (String prefix matching), not loop-body concatenation.
defmodule PrismaticWeb.BlogComponents do
  @moduledoc """
  Reusable Phoenix.Component library for the platform blog.

  All components are parameterized by atoms or primitives mapped to Tailwind
  utility classes via `PrismaticWeb.Blog.Articles.category_gradient/1` and
  local helpers. FLLM-compliant: no inline styles, no `<style>` blocks, no
  custom CSS classes — Tailwind utilities only.

  ## Components

    * `article_card/1` — grid-ready card with cover or category gradient fallback
    * `featured_banner/1` — large hero card for the featured article on the index
    * `article_hero/1` — show-page hero with cover image + gradient overlay
    * `article_meta/1` — date / reading-time / author strip
    * `article_toc/1` — server-rendered table of contents from h2/h3 headings
    * `article_share/1` — share buttons (copy / X / LinkedIn / Hacker News)
    * `article_related_grid/1` — 3-up related articles grid
    * `article_siblings_nav/1` — previous / next within the same category
    * `tag_cloud/1` — tag frequency pill cloud
    * `category_pill/1` — colored category badge
    * `reading_progress_rail/1` — top-of-page scroll progress bar (driven by JS hook)
  """
  use Phoenix.Component

  import PrismaticWeb.Components.TypographyComponents, only: [prose_content: 1]

  alias PrismaticWeb.Blog.Articles

  @doc """
  Grid card for an article. Renders cover image if present, otherwise a
  category-tinted gradient block with the article title overlay.
  """
  attr :article, :map, required: true
  attr :href, :string, default: nil
  attr :class, :string, default: ""

  def article_card(assigns) do
    assigns =
      assigns
      |> assign(:href, assigns[:href] || "/blog/#{assigns.article.slug}")
      |> assign(:gradient, Articles.category_gradient(assigns.article.category))

    ~H"""
    <.link
      navigate={@href}
      class={[
        "group block rounded-xl border border-gray-800 bg-gray-900 overflow-hidden transition-all duration-200",
        "hover:border-indigo-500/60 hover:-translate-y-0.5 hover:shadow-xl hover:shadow-indigo-500/10",
        @class
      ]}
    >
      <div class={[
        "relative aspect-[16/9] bg-gradient-to-br flex items-end p-5",
        @gradient
      ]}>
        <div class="absolute inset-0 bg-black/20 group-hover:bg-black/10 transition-colors"></div>
        <div :if={@article.featured} class="absolute top-3 right-3 z-10">
          <span class="inline-flex items-center gap-1 px-2 py-0.5 rounded-full text-[10px] font-bold uppercase tracking-wider bg-yellow-400/90 text-yellow-950">
            <svg class="w-3 h-3" fill="currentColor" viewBox="0 0 20 20">
              <path d="M9.049 2.927c.3-.921 1.603-.921 1.902 0l1.07 3.292a1 1 0 00.95.69h3.462c.969 0 1.371 1.24.588 1.81l-2.8 2.034a1 1 0 00-.364 1.118l1.07 3.292c.3.921-.755 1.688-1.54 1.118l-2.8-2.034a1 1 0 00-1.175 0l-2.8 2.034c-.784.57-1.838-.197-1.539-1.118l1.07-3.292a1 1 0 00-.364-1.118L2.98 8.72c-.783-.57-.38-1.81.588-1.81h3.461a1 1 0 00.951-.69l1.07-3.292z" />
            </svg>
            Featured
          </span>
        </div>
        <.category_pill category={@article.category} class="relative z-10" />
      </div>

      <div class="p-6">
        <h2 class="text-xl font-semibold text-white group-hover:text-indigo-400 transition-colors mb-2 line-clamp-2">
          {@article.title}
        </h2>
        <p class="text-gray-400 text-sm line-clamp-3 mb-4">
          {@article.summary}
        </p>

        <.article_meta article={@article} size={:sm} />

        <div class="mt-4 flex flex-wrap gap-1.5">
          <span
            :for={tag <- Enum.take(@article.tags, 3)}
            class="px-2 py-0.5 bg-gray-800 text-gray-400 rounded text-xs"
          >
            {tag}
          </span>
          <span
            :if={Enum.count(@article.tags) > 3}
            class="px-2 py-0.5 bg-gray-800 text-gray-500 rounded text-xs"
          >
            +{Enum.count(@article.tags) - 3}
          </span>
        </div>
      </div>
    </.link>
    """
  end

  @doc """
  Oversized featured banner — use for the single primary featured article
  above the main grid.
  """
  attr :article, :map, required: true

  def featured_banner(assigns) do
    assigns = assign(assigns, :gradient, Articles.category_gradient(assigns.article.category))

    ~H"""
    <.link
      navigate={"/blog/#{@article.slug}"}
      class="group block relative rounded-2xl overflow-hidden border border-gray-800 hover:border-indigo-500/60 transition-all mb-12"
    >
      <div class={["absolute inset-0 bg-gradient-to-br", @gradient]}></div>
      <div class="absolute inset-0 bg-gradient-to-t from-black/80 via-black/40 to-transparent"></div>
      <div class="relative p-8 md:p-12 min-h-[320px] md:min-h-[400px] flex flex-col justify-end">
        <div class="flex items-center gap-3 mb-4">
          <span class="inline-flex items-center gap-1 px-2.5 py-1 rounded-full text-xs font-bold uppercase tracking-wider bg-yellow-400 text-yellow-950">
            Featured
          </span>
          <.category_pill category={@article.category} />
        </div>
        <h2 class="text-3xl md:text-5xl font-bold text-white mb-4 group-hover:text-indigo-300 transition-colors max-w-4xl">
          {@article.title}
        </h2>
        <p class="text-lg text-gray-200 mb-6 max-w-3xl line-clamp-3">
          {@article.summary}
        </p>
        <.article_meta article={@article} size={:md} tint={:light} />
      </div>
    </.link>
    """
  end

  @doc """
  Show-page article hero. Uses cover_image if present, else category gradient.
  """
  attr :article, :map, required: true

  def article_hero(assigns) do
    assigns = assign(assigns, :gradient, Articles.category_gradient(assigns.article.category))

    ~H"""
    <header class="relative mb-10 rounded-2xl overflow-hidden border border-gray-800">
      <div class={["absolute inset-0 bg-gradient-to-br", @gradient]}></div>
      <img
        :if={@article.cover_image}
        src={@article.cover_image}
        alt={@article.image_alt}
        class="absolute inset-0 w-full h-full object-cover opacity-60"
        loading="eager"
      />
      <div class="absolute inset-0 bg-gradient-to-t from-black via-black/70 to-black/40"></div>

      <div class="relative p-8 md:p-12 min-h-[340px] flex flex-col justify-end">
        <div class="flex items-center gap-3 mb-4 flex-wrap">
          <.category_pill category={@article.category} />
          <span
            :if={@article.featured}
            class="inline-flex items-center gap-1 px-2.5 py-0.5 rounded-full text-xs font-bold uppercase tracking-wider bg-yellow-400/90 text-yellow-950"
          >
            Featured
          </span>
        </div>

        <h1 class="text-3xl md:text-5xl font-bold text-white mb-3 leading-tight">
          {@article.title}
        </h1>

        <p class="text-lg md:text-xl text-gray-200 mb-6 max-w-3xl">
          {@article.subtitle}
        </p>

        <.article_meta article={@article} size={:md} tint={:light} />
      </div>
    </header>
    """
  end

  @doc """
  Compact metadata strip (date · reading time · author).
  """
  attr :article, :map, required: true
  attr :size, :atom, values: [:sm, :md], default: :sm
  attr :tint, :atom, values: [:dark, :light], default: :dark

  def article_meta(assigns) do
    assigns = assign(assigns, :text_class, meta_text_class(assigns.tint))
    assigns = assign(assigns, :size_class, if(assigns.size == :md, do: "text-sm", else: "text-xs"))

    ~H"""
    <div class={["flex items-center gap-3 flex-wrap", @text_class, @size_class]}>
      <span class="inline-flex items-center gap-1.5">
        <svg class="w-3.5 h-3.5 opacity-70" fill="none" stroke="currentColor" viewBox="0 0 24 24">
          <path
            stroke-linecap="round"
            stroke-linejoin="round"
            stroke-width="2"
            d="M8 7V3m8 4V3m-9 8h10M5 21h14a2 2 0 002-2V7a2 2 0 00-2-2H5a2 2 0 00-2 2v12a2 2 0 002 2z"
          />
        </svg>
        {Calendar.strftime(@article.published_at, "%b %d, %Y")}
      </span>
      <span class="opacity-40">·</span>
      <span class="inline-flex items-center gap-1.5">
        <svg class="w-3.5 h-3.5 opacity-70" fill="none" stroke="currentColor" viewBox="0 0 24 24">
          <path
            stroke-linecap="round"
            stroke-linejoin="round"
            stroke-width="2"
            d="M12 8v4l3 3m6-3a9 9 0 11-18 0 9 9 0 0118 0z"
          />
        </svg>
        {@article.reading_time_min} min read
      </span>
      <span class="opacity-40">·</span>
      <span class="inline-flex items-center gap-1.5">
        <svg class="w-3.5 h-3.5 opacity-70" fill="none" stroke="currentColor" viewBox="0 0 24 24">
          <path
            stroke-linecap="round"
            stroke-linejoin="round"
            stroke-width="2"
            d="M16 7a4 4 0 11-8 0 4 4 0 018 0zM12 14a7 7 0 00-7 7h14a7 7 0 00-7-7z"
          />
        </svg>
        {@article.author}
      </span>
    </div>
    """
  end

  defp meta_text_class(:light), do: "text-gray-200"
  defp meta_text_class(:dark), do: "text-gray-500"

  @doc """
  Server-rendered table of contents from markdown h2/h3 headings.
  Headings are scraped from the raw markdown source, NOT the rendered HTML,
  to keep it cheap. The TOC is sticky on lg+ screens.
  """
  attr :content, :string, required: true

  def article_toc(assigns) do
    assigns = assign(assigns, :headings, extract_headings(assigns.content))

    ~H"""
    <aside :if={@headings != []} class="hidden lg:block" aria-label="Table of contents">
      <div class="sticky top-8">
        <h3 class="text-xs font-semibold text-gray-500 uppercase tracking-wider mb-3">
          On this page
        </h3>
        <nav
          id="article-toc"
          phx-hook="ScrollSpy"
          data-selector="#article-body h2, #article-body h3"
          class="space-y-1 text-sm border-l border-gray-800"
        >
          <a
            :for={%{id: id, text: text, level: level} <- @headings}
            href={"##{id}"}
            data-toc-target={id}
            class={[
              "block border-l-2 border-transparent hover:border-indigo-500 hover:text-white transition-colors py-1",
              toc_indent(level)
            ]}
          >
            {text}
          </a>
        </nav>
      </div>
    </aside>
    """
  end

  defp toc_indent(2), do: "pl-3 text-gray-400 -ml-0.5"
  defp toc_indent(3), do: "pl-6 text-gray-500 text-xs -ml-0.5"
  defp toc_indent(_), do: "pl-3 text-gray-500 -ml-0.5"

  # Extracts h2/h3 from markdown. Returns a list of %{id, text, level}.
  # IDs are slugified so the rendered HTML <h2 id="..."> matches.
  @doc false
  @spec extract_headings(String.t()) :: [%{id: String.t(), text: String.t(), level: 2 | 3}]
  def extract_headings(content) when is_binary(content) do
    content
    |> String.split("\n", trim: false)
    |> Enum.reduce({[], false}, &step_heading/2)
    |> elem(0)
    |> Enum.reverse()
  end

  def extract_headings(_), do: []

  defp step_heading("```" <> _, {acc, in_fence?}), do: {acc, not in_fence?}
  defp step_heading(_line, {acc, true}), do: {acc, true}

  defp step_heading(line, {acc, false}) do
    case heading_match(line) do
      [h] -> {[h | acc], false}
      [] -> {acc, false}
    end
  end

  defp heading_match("## " <> rest), do: [%{level: 2, text: rest, id: slugify(rest)}]
  defp heading_match("### " <> rest), do: [%{level: 3, text: rest, id: slugify(rest)}]
  defp heading_match(_), do: []

  @doc false
  @spec slugify(String.t()) :: String.t()
  def slugify(text) do
    text
    |> String.downcase()
    |> String.replace(~r/[^a-z0-9\s-]/u, "")
    |> String.replace(~r/\s+/, "-")
    |> String.trim("-")
  end

  @doc """
  Social share buttons. Emits pure anchor links to share intents; no JS
  required for most networks. The "copy link" button uses the CopyToClipboard
  hook already registered in app.js.
  """
  attr :article, :map, required: true
  attr :base_url, :string, default: ""

  def article_share(assigns) do
    assigns =
      assigns
      |> assign(:url, "#{assigns.base_url}/blog/#{assigns.article.slug}")
      |> assign(:title_enc, URI.encode(assigns.article.title))

    ~H"""
    <div class="flex flex-wrap items-center gap-2" aria-label="Share this article">
      <span class="text-xs font-medium text-gray-500 uppercase tracking-wider mr-1">Share</span>

      <a
        href={"https://twitter.com/intent/tweet?url=#{URI.encode(@url)}&text=#{@title_enc}"}
        target="_blank"
        rel="noopener noreferrer"
        class="inline-flex items-center gap-1.5 px-3 py-1.5 bg-gray-800 hover:bg-gray-700 text-gray-300 hover:text-white rounded-lg text-sm transition-colors"
      >
        <svg class="w-4 h-4" fill="currentColor" viewBox="0 0 24 24">
          <path d="M18.244 2.25h3.308l-7.227 8.26 8.502 11.24H16.17l-5.214-6.817L4.99 21.75H1.68l7.73-8.835L1.254 2.25H8.08l4.713 6.231zm-1.161 17.52h1.833L7.084 4.126H5.117z" />
        </svg>
        X
      </a>

      <a
        href={"https://www.linkedin.com/sharing/share-offsite/?url=#{URI.encode(@url)}"}
        target="_blank"
        rel="noopener noreferrer"
        class="inline-flex items-center gap-1.5 px-3 py-1.5 bg-gray-800 hover:bg-gray-700 text-gray-300 hover:text-white rounded-lg text-sm transition-colors"
      >
        <svg class="w-4 h-4" fill="currentColor" viewBox="0 0 24 24">
          <path d="M20.447 20.452h-3.554v-5.569c0-1.328-.027-3.037-1.852-3.037-1.853 0-2.136 1.445-2.136 2.939v5.667H9.351V9h3.414v1.561h.046c.477-.9 1.637-1.85 3.37-1.85 3.601 0 4.267 2.37 4.267 5.455v6.286zM5.337 7.433a2.062 2.062 0 01-2.063-2.065 2.063 2.063 0 112.063 2.065zm1.782 13.019H3.555V9h3.564v11.452zM22.225 0H1.771C.792 0 0 .774 0 1.729v20.542C0 23.227.792 24 1.771 24h20.451C23.2 24 24 23.227 24 22.271V1.729C24 .774 23.2 0 22.222 0h.003z" />
        </svg>
        LinkedIn
      </a>

      <a
        href={"https://news.ycombinator.com/submitlink?u=#{URI.encode(@url)}&t=#{@title_enc}"}
        target="_blank"
        rel="noopener noreferrer"
        class="inline-flex items-center gap-1.5 px-3 py-1.5 bg-gray-800 hover:bg-gray-700 text-gray-300 hover:text-white rounded-lg text-sm transition-colors"
      >
        <svg class="w-4 h-4" fill="currentColor" viewBox="0 0 24 24">
          <path d="M0 24V0h24v24H0zM6.951 5.896l4.112 7.708v5.064h1.583v-4.972l4.148-7.8h-1.749l-2.457 4.875c-.372.745-.688 1.434-.688 1.434s-.297-.708-.651-1.434L8.831 5.896h-1.88z" />
        </svg>
        HN
      </a>

      <button
        type="button"
        id={"copy-link-#{@article.slug}"}
        phx-hook="CopyToClipboard"
        data-copy-value={@url}
        class="inline-flex items-center gap-1.5 px-3 py-1.5 bg-gray-800 hover:bg-gray-700 text-gray-300 hover:text-white rounded-lg text-sm transition-colors"
      >
        <svg class="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
          <path
            stroke-linecap="round"
            stroke-linejoin="round"
            stroke-width="2"
            d="M13.828 10.172a4 4 0 00-5.656 0l-4 4a4 4 0 105.656 5.656l1.102-1.101m-.758-4.899a4 4 0 005.656 0l4-4a4 4 0 00-5.656-5.656l-1.1 1.1"
          />
        </svg>
        Copy link
      </button>
    </div>
    """
  end

  @doc """
  3-up related articles grid.
  """
  attr :articles, :list, required: true
  attr :title, :string, default: "Continue reading"

  def article_related_grid(assigns) do
    ~H"""
    <section :if={@articles != []} class="mt-16" aria-labelledby="related-heading">
      <div class="flex items-baseline justify-between mb-6">
        <h2 id="related-heading" class="text-2xl font-bold text-white">{@title}</h2>
        <.link navigate="/blog" class="text-sm text-indigo-400 hover:text-indigo-300">Browse all →</.link>
      </div>
      <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-6">
        <.article_card :for={article <- @articles} article={article} />
      </div>
    </section>
    """
  end

  @doc """
  Previous / next article within the same category.
  """
  attr :prev, :map, default: nil
  attr :next, :map, default: nil

  def article_siblings_nav(assigns) do
    ~H"""
    <nav
      :if={@prev || @next}
      class="mt-12 grid grid-cols-1 md:grid-cols-2 gap-4"
      aria-label="Category navigation"
    >
      <.link
        :if={@prev}
        navigate={"/blog/#{@prev.slug}"}
        class="group block p-5 bg-gray-900 border border-gray-800 rounded-xl hover:border-indigo-500/60 transition-all"
      >
        <p class="text-xs text-gray-500 uppercase tracking-wider mb-1 flex items-center gap-1">
          <svg class="w-3 h-3" fill="none" stroke="currentColor" viewBox="0 0 24 24">
            <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M15 19l-7-7 7-7" />
          </svg>
          Previous in category
        </p>
        <p class="text-white font-medium group-hover:text-indigo-400 transition-colors line-clamp-2">
          {@prev.title}
        </p>
      </.link>
      <div :if={!@prev}></div>

      <.link
        :if={@next}
        navigate={"/blog/#{@next.slug}"}
        class="group block p-5 bg-gray-900 border border-gray-800 rounded-xl hover:border-indigo-500/60 transition-all md:text-right"
      >
        <p class="text-xs text-gray-500 uppercase tracking-wider mb-1 flex items-center md:justify-end gap-1">
          Next in category
          <svg class="w-3 h-3" fill="none" stroke="currentColor" viewBox="0 0 24 24">
            <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M9 5l7 7-7 7" />
          </svg>
        </p>
        <p class="text-white font-medium group-hover:text-indigo-400 transition-colors line-clamp-2">
          {@next.title}
        </p>
      </.link>
    </nav>
    """
  end

  @doc """
  Tag frequency cloud. Larger tags are more popular.
  """
  attr :tags, :list, required: true, doc: "list of {tag, count} tuples"
  attr :active, :string, default: nil

  def tag_cloud(assigns) do
    assigns = assign(assigns, :max, max_count(assigns.tags))

    ~H"""
    <div class="flex flex-wrap gap-2">
      <.link
        :for={{tag, count} <- @tags}
        navigate={"/blog/tag/#{tag}"}
        class={[
          "inline-flex items-center gap-1 rounded-full border transition-colors",
          tag_size_class(count, @max),
          if(@active == tag,
            do: "bg-indigo-600 text-white border-indigo-500",
            else: "bg-gray-800 text-gray-300 border-gray-700 hover:bg-gray-700 hover:text-white"
          )
        ]}
      >
        <span>{tag}</span>
        <span class="opacity-60 text-xs">{count}</span>
      </.link>
    </div>
    """
  end

  defp max_count([]), do: 1
  defp max_count(tags), do: tags |> Enum.map(fn {_t, c} -> c end) |> Enum.max()

  defp tag_size_class(count, max) when max > 0 do
    ratio = count / max

    cond do
      ratio >= 0.75 -> "px-4 py-1.5 text-sm font-semibold"
      ratio >= 0.4 -> "px-3 py-1 text-sm"
      true -> "px-2.5 py-0.5 text-xs"
    end
  end

  defp tag_size_class(_, _), do: "px-2.5 py-0.5 text-xs"

  @doc """
  Colored category badge. `format_category/1` is shared with other components.
  """
  attr :category, :atom, required: true
  attr :class, :string, default: ""

  def category_pill(assigns) do
    ~H"""
    <span class={[
      "inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium",
      category_color(@category),
      @class
    ]}>
      {format_category(@category)}
    </span>
    """
  end

  @doc """
  Top-of-page reading progress bar driven by the ReadingProgress JS hook.
  """
  def reading_progress_rail(assigns) do
    ~H"""
    <div
      id="reading-progress"
      phx-hook="ReadingProgress"
      data-target="#article-body"
      class="fixed top-0 left-0 right-0 z-50 h-1 bg-transparent pointer-events-none"
    >
      <div
        id="reading-progress-bar"
        class="h-full bg-gradient-to-r from-indigo-500 via-purple-500 to-pink-500 w-0 transition-[width] duration-100"
      >
      </div>
    </div>
    """
  end

  @doc "Human-readable category name."
  @spec format_category(atom()) :: String.t()
  def format_category(:evolution), do: "Evolution"
  def format_category(:engineering), do: "Engineering"
  def format_category(:architecture), do: "Architecture"
  def format_category(:intelligence), do: "Intelligence"
  def format_category(:security), do: "Security"
  def format_category(:tutorial), do: "Tutorial"
  def format_category(:product), do: "Product"
  def format_category(:deep_dive), do: "Deep Dive"
  def format_category(:announcement), do: "Announcement"
  def format_category(cat), do: cat |> to_string() |> String.capitalize()

  @doc "Tailwind classes for the category badge tint."
  @spec category_color(atom()) :: String.t()
  def category_color(:evolution), do: "bg-purple-500/20 text-purple-300 border border-purple-500/30"
  def category_color(:engineering), do: "bg-blue-500/20 text-blue-300 border border-blue-500/30"
  def category_color(:architecture), do: "bg-emerald-500/20 text-emerald-300 border border-emerald-500/30"
  def category_color(:intelligence), do: "bg-amber-500/20 text-amber-300 border border-amber-500/30"
  def category_color(:security), do: "bg-red-500/20 text-red-300 border border-red-500/30"
  def category_color(:tutorial), do: "bg-indigo-500/20 text-indigo-300 border border-indigo-500/30"
  def category_color(:product), do: "bg-violet-500/20 text-violet-300 border border-violet-500/30"
  def category_color(:deep_dive), do: "bg-slate-500/20 text-slate-300 border border-slate-500/30"
  def category_color(:announcement), do: "bg-yellow-500/20 text-yellow-300 border border-yellow-500/30"
  def category_color(_), do: "bg-gray-500/20 text-gray-300 border border-gray-500/30"

  @doc """
  Renders the article body with prose styling. Injects heading IDs into h2/h3
  elements so the TOC anchors work. The caller passes already-HTML content.
  """
  attr :html, :string, required: true

  def article_body(assigns) do
    assigns = assign(assigns, :html, inject_heading_ids(assigns.html))

    ~H"""
    <div id="article-body" phx-hook="CopyCode" phx-update="ignore" class="prose-content">
      <.prose_content size={:lg}>
        {Phoenix.HTML.raw(@html)}
      </.prose_content>
    </div>
    """
  end

  # Server-side h2/h3 ID injection. This is intentionally simple — the markdown
  # renderer emits `<h2>text</h2>` with no attributes, and we turn that into
  # `<h2 id="text-slug">text</h2>` so TOC anchors work without JS.
  @doc false
  @spec inject_heading_ids(String.t()) :: String.t()
  def inject_heading_ids(html) when is_binary(html) do
    html
    |> then(&Regex.replace(~r{<h2>([^<]+)</h2>}u, &1, fn _, text -> build_heading(2, text) end))
    |> then(&Regex.replace(~r{<h3>([^<]+)</h3>}u, &1, fn _, text -> build_heading(3, text) end))
  end

  def inject_heading_ids(other), do: other

  defp build_heading(level, text) do
    id = slugify(strip_tags(text))

    ~s(<h#{level} id="#{id}" class="scroll-mt-24 group"><a href="##{id}" class="opacity-0 group-hover:opacity-100 transition-opacity mr-2 text-indigo-400 no-underline">#</a>#{text}</h#{level}>)
  end

  defp strip_tags(html) do
    String.replace(html, ~r/<[^>]+>/u, "")
  end
end
