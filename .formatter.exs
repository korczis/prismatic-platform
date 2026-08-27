[
  plugins: [
    Quokka,
    Phoenix.LiveView.HTMLFormatter,
    TailwindFormatter,
    JsonFormatter
  ],
  inputs:
    [
      "mix.exs",
      "config/*.exs",
      # JSON files (markdown disabled due to compatibility issues with complex MD).
      # Root JSON is listed explicitly rather than globbed: `*.json` also matched
      # pack-sources' generated *.zip.manifest.json, and because Mix's formatter
      # does not consult .gitignore, that artifact blocked every commit in the
      # repository until someone formatted or deleted it.
      ".mcp.json",
      "package.json",
      "github-cli-installation-plan.json",
      # Exclude .claude/session-context/ (large auto-generated metrics files)
      ".claude/*.json",
      ".claude/agents/**/*.json",
      ".claude/graphs/**/*.json",
      ".claude/modules/**/*.json",
      ".claude/quality-dna/**/*.json",
      ".claude/workflows/**/*.json",
      "priv/repo/**/*.json",
      "priv/static/**/*.json",
      "priv/glossary/**/*.json"
    ] ++
      # `--` is right-associative in Elixir: `a -- b -- c` parses as
      # `a -- (b -- c)`, not `(a -- b) -- c`. With no commit-gate report on
      # disk at evaluation time, `b -- c` collapsed to `[]` and the whole
      # expression became `a -- []` — silently keeping every path this was
      # meant to exclude. Confirmed directly: mix format still flagged
      # .aiad/reports/advisory-review/latest.json after adding that
      # exclusion, and `elixir -e` reproduced the same collapse on a
      # three-element toy list. Parenthesized explicitly for left-to-right
      # subtraction regardless of which reports happen to exist on disk.
      ((Path.wildcard(".aiad/**/*.json") --
          Path.wildcard(".aiad/reports/commit-gate/*.json")) --
         Path.wildcard(".aiad/reports/advisory-review/*.json")) --
        Path.wildcard(".aiad/cache/**/*.json"),
  subdirectories: ["apps/*"],
  # TailwindFormatter configuration
  tailwind: [
    # Sort Tailwind classes in class attributes
    class_attributes: ["class", "classes"],
    # Phoenix/LiveView specific attributes
    heex_class_attributes: ["class", "classes", "phx-feedback-for"]
  ],
  # MarkdownFormatter configuration
  markdown: [
    line_length: 100
  ]
]
