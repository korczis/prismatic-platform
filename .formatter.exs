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
      # JSON files (markdown disabled due to compatibility issues with complex MD)
      "*.json",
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
      (Path.wildcard(".aiad/**/*.json") --
         Path.wildcard(".aiad/reports/commit-gate/*.json")),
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
