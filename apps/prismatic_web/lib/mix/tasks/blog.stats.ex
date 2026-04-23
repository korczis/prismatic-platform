defmodule Mix.Tasks.Blog.Stats do
  @shortdoc "Prints platform blog content statistics (counts, length distribution, tags)."

  @moduledoc """
  Platform blog content statistics — totals, length buckets, category
  distribution, tag frequency, metadata gaps. Read-only; inspects the
  markdown files in `priv/content/blog` and inline article modules loaded
  into the ETS registry.

      mix blog.stats
      mix blog.stats --json

  Flags:

    * `--json` — emit machine-readable JSON instead of the formatted table
  """
  use Mix.Task

  alias PrismaticWeb.Blog.Articles

  @impl Mix.Task
  def run(args) do
    {opts, _, _} = OptionParser.parse(args, switches: [json: :boolean])
    Mix.Task.run("app.start")

    articles = Articles.list_articles()
    stats = compute_stats(articles)

    if opts[:json] do
      IO.puts(Jason.encode!(stats, pretty: true))
    else
      print_report(stats)
    end

    :ok
  end

  @doc false
  @spec compute_stats([map()]) :: map()
  def compute_stats(articles) do
    lengths = Enum.map(articles, &String.length(&1.content || ""))

    buckets =
      Enum.reduce(lengths, %{stub: 0, short: 0, medium: 0, long: 0}, fn len, acc ->
        cond do
          len < 2_000 -> Map.update!(acc, :stub, &(&1 + 1))
          len < 5_000 -> Map.update!(acc, :short, &(&1 + 1))
          len < 15_000 -> Map.update!(acc, :medium, &(&1 + 1))
          true -> Map.update!(acc, :long, &(&1 + 1))
        end
      end)

    tag_counts =
      articles
      |> Enum.flat_map(& &1.tags)
      |> Enum.frequencies()

    category_counts =
      articles
      |> Enum.frequencies_by(& &1.category)
      |> Map.new(fn {k, v} -> {to_string(k), v} end)

    missing =
      %{
        cover_image: Enum.count(articles, &is_nil(&1.cover_image)),
        related_articles: Enum.count(articles, &(&1.related_articles == [])),
        related_glossary: Enum.count(articles, &(&1.related_glossary == [])),
        featured: Enum.count(articles, & &1.featured)
      }

    %{
      total: length(articles),
      length_buckets: buckets,
      length_min: Enum.min(lengths, fn -> 0 end),
      length_max: Enum.max(lengths, fn -> 0 end),
      length_avg: if(lengths == [], do: 0, else: div(Enum.sum(lengths), length(lengths))),
      categories: category_counts,
      unique_tags: map_size(tag_counts),
      top_tags: tag_counts |> Enum.sort_by(&elem(&1, 1), :desc) |> Enum.take(20),
      metadata: missing
    }
  end

  defp print_report(stats) do
    IO.puts("")
    IO.puts(IO.ANSI.bright() <> "Prismatic Blog — Content Report" <> IO.ANSI.reset())
    IO.puts(String.duplicate("─", 60))
    IO.puts("Total articles:     #{stats.total}")
    IO.puts("Featured articles:  #{stats.metadata.featured}")
    IO.puts("Unique tags:        #{stats.unique_tags}")
    IO.puts("")

    IO.puts(IO.ANSI.cyan() <> "Length distribution" <> IO.ANSI.reset())
    IO.puts("  stub  (<2K):    #{stats.length_buckets.stub}")
    IO.puts("  short (<5K):    #{stats.length_buckets.short}")
    IO.puts("  medium (<15K):  #{stats.length_buckets.medium}")
    IO.puts("  long  (>15K):   #{stats.length_buckets.long}")
    IO.puts("  min / avg / max: #{stats.length_min} / #{stats.length_avg} / #{stats.length_max} chars")
    IO.puts("")

    IO.puts(IO.ANSI.cyan() <> "Categories" <> IO.ANSI.reset())

    stats.categories
    |> Enum.sort_by(&elem(&1, 1), :desc)
    |> Enum.each(fn {cat, count} ->
      IO.puts("  #{String.pad_trailing(to_string(cat), 16)} #{count}")
    end)

    IO.puts("")
    IO.puts(IO.ANSI.cyan() <> "Top tags" <> IO.ANSI.reset())

    Enum.each(stats.top_tags, fn {tag, count} ->
      IO.puts("  #{String.pad_trailing(tag, 28)} #{count}")
    end)

    IO.puts("")
    IO.puts(IO.ANSI.yellow() <> "Metadata gaps" <> IO.ANSI.reset())
    IO.puts("  missing cover_image:       #{stats.metadata.cover_image}")
    IO.puts("  no explicit related refs:  #{stats.metadata.related_articles}")
    IO.puts("  no glossary refs:          #{stats.metadata.related_glossary}")
    IO.puts("")
  end
end
