defmodule Mix.Tasks.Promo.BaselineImagesJson do
  @shortdoc "Write enriched JSON baseline of broken promo image-asset refs."

  @moduledoc """
  Regenerate `.aiad/baselines/promo-broken-images.json` — the enriched
  sidecar to `promo-broken-images.count`.

  The `.count` file is the load-bearing ratchet (compared by
  `scripts/validate-promo-broken-images.sh check`). The `.json` file
  exists for human review: it lists every violation, sorted by file +
  message, and groups counts by missing-path prefix so reviewers can
  spot which directories carry the most debt.

  ## Usage

      mix promo.baseline_images_json
      mix promo.baseline_images_json --output some/other/path.json

  Re-run after fixing or accepting broken-image regressions to keep
  the JSON consistent with the `.count` baseline.

  ## Output schema

  ```json
  {
    "total": 161,
    "generated_at": "2026-05-03T08:00:00Z",
    "command": "mix promo.baseline_images_json",
    "violations": [
      {"file": "blog/foo.md", "path": "/images/blog/foo.png", "kind": "frontmatter image field"},
      ...
    ],
    "summary_by_prefix": {
      "/images/blog/": 126,
      "/images/dd/": 12,
      ...
    }
  }
  ```
  """

  use Mix.Task

  alias Mix.Tasks.Promo.Passes.BrokenImageAssetLink

  @default_output ".aiad/baselines/promo-broken-images.json"
  @content_root "apps/prismatic_web/priv/content"

  @impl Mix.Task
  def run(args) do
    {opts, _, _} = OptionParser.parse(args, switches: [output: :string])
    output = Keyword.get(opts, :output, @default_output)

    repo_root = repo_root!()
    content_root = Path.join(repo_root, @content_root)

    if !File.dir?(content_root), do: Mix.raise("Content directory not found: #{content_root}")

    files = Path.wildcard(Path.join(content_root, "**/*.md"))

    violations =
      case BrokenImageAssetLink.run(files, content_root: content_root, check: true) do
        {:violations, list} -> list
        {:ok, _} -> []
      end

    payload = build_payload(violations)
    json = Jason.encode!(payload, pretty: true)

    output_path = Path.join(repo_root, output)
    File.mkdir_p!(Path.dirname(output_path))
    File.write!(output_path, json <> "\n")

    Mix.shell().info(
      "Wrote #{output} — #{payload.total} violations across #{map_size(payload.summary_by_prefix)} prefix groups"
    )
  end

  defp build_payload(violations) do
    sorted =
      violations
      |> Enum.map(&render_violation/1)
      |> Enum.sort_by(&{&1.file, &1.path})

    %{
      total: length(sorted),
      generated_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601(),
      command: "mix promo.baseline_images_json",
      violations: sorted,
      summary_by_prefix: group_by_prefix(sorted)
    }
  end

  defp render_violation(%{file: file, message: msg, pass: _pass}) do
    %{
      file: file,
      path: extract_path(msg),
      kind: extract_kind(msg)
    }
  end

  defp extract_path(msg) do
    case Regex.run(~r/`([^`]+)`/, msg) do
      [_, p] -> p
      _ -> ""
    end
  end

  defp extract_kind(msg) do
    case Regex.run(~r/Broken image asset \(([^)]+)\)/, msg) do
      [_, k] -> k
      _ -> "unknown"
    end
  end

  # Group by the first 2 path segments (e.g. "/images/blog/foo.png" → "/images/blog/").
  # Fall back to "/" when the path is shallower than 2 segments.
  defp group_by_prefix(violations) do
    violations
    |> Enum.frequencies_by(&prefix_for/1)
    |> Enum.sort_by(fn {_k, v} -> -v end)
    |> Map.new()
  end

  defp prefix_for(%{path: path}) do
    case String.split(path, "/", trim: true) do
      [a, b | _] -> "/#{a}/#{b}/"
      [a] -> "/#{a}"
      _ -> "/"
    end
  end

  defp repo_root! do
    case System.cmd("git", ["rev-parse", "--show-toplevel"]) do
      {top, 0} -> String.trim(top)
      _ -> Mix.raise("promo.baseline_images_json must run inside a git repo")
    end
  end
end
