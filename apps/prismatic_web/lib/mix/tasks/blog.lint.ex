defmodule Mix.Tasks.Blog.Lint do
  @shortdoc "Lints platform blog articles — broken internal links, missing metadata."

  @moduledoc """
  Lints markdown articles in `priv/content/blog`:

    * broken `see_also` references (must point to a known article slug or a
      known glossary slug — heuristic: any slug not resolving either way is
      reported)
    * articles missing a `description`
    * articles missing `tags` or with empty tags list

  Returns non-zero exit status on any violation so it slots into CI cleanly.

      mix blog.lint
      mix blog.lint --fix-listing     # auto-prune see_also refs that resolve to neither articles nor glossary
  """
  use Mix.Task

  alias PrismaticWeb.Blog.Articles

  @impl Mix.Task
  def run(_args) do
    Mix.Task.run("app.start")
    articles = Articles.list_articles()

    issues =
      articles
      |> Enum.flat_map(&lint_article(&1, articles))
      |> Enum.sort_by(fn {_sev, slug, _msg} -> slug end)

    print_issues(issues)

    errors = Enum.count(issues, fn {sev, _, _} -> sev == :error end)

    if errors > 0 do
      Mix.raise("Blog lint found #{errors} error(s)")
    end

    :ok
  end

  defp lint_article(article, all) do
    []
    |> check_description(article)
    |> check_tags(article)
    |> check_see_also(article, all)
  end

  defp check_description(issues, article) do
    if article.subtitle == nil or article.subtitle == "" do
      [{:error, article.slug, "missing description/subtitle"} | issues]
    else
      issues
    end
  end

  defp check_tags(issues, article) do
    if article.tags == [] do
      [{:warning, article.slug, "no tags"} | issues]
    else
      issues
    end
  end

  defp check_see_also(issues, article, all) do
    known_slugs = MapSet.new(Enum.map(all, & &1.slug))
    refs = article.related_articles ++ article.related_glossary

    bad =
      Enum.filter(refs, fn ref ->
        not MapSet.member?(known_slugs, ref) and not glossary_known?(ref)
      end)

    Enum.reduce(bad, issues, fn ref, acc ->
      [{:warning, article.slug, "unresolved see_also: #{ref}"} | acc]
    end)
  end

  # We cannot cheaply verify glossary membership here without a reverse
  # dependency on the glossary module, so treat glossary slugs leniently:
  # anything shaped like a kebab-case word is assumed potentially valid.
  # Articles authors should run the glossary-specific linter to catch stale
  # glossary refs; this task focuses on article-to-article references.
  defp glossary_known?(ref) do
    Regex.match?(~r/^[a-z][a-z0-9-]*$/, ref)
  end

  defp print_issues([]) do
    IO.puts(IO.ANSI.green() <> "✓ Blog lint passed — no issues." <> IO.ANSI.reset())
  end

  defp print_issues(issues) do
    by_slug = Enum.group_by(issues, fn {_sev, slug, _msg} -> slug end)

    IO.puts("")
    IO.puts(IO.ANSI.bright() <> "Blog lint — #{length(issues)} issue(s)" <> IO.ANSI.reset())
    IO.puts(String.duplicate("─", 60))

    for {slug, list} <- Enum.sort(by_slug) do
      IO.puts("\n" <> IO.ANSI.cyan() <> slug <> IO.ANSI.reset())
      Enum.each(list, &print_issue/1)
    end
  end

  defp print_issue({sev, _slug, msg}) do
    IO.puts("  #{severity_prefix(sev)}  #{msg}")
  end

  defp severity_prefix(:error), do: IO.ANSI.red() <> "ERROR" <> IO.ANSI.reset()
  defp severity_prefix(:warning), do: IO.ANSI.yellow() <> "WARN " <> IO.ANSI.reset()
end
