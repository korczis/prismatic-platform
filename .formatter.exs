[
  plugins: [
    Quokka,
    Phoenix.LiveView.HTMLFormatter,
    TailwindFormatter,
    JsonFormatter
  ],
  inputs: [
    "mix.exs",
    "config/*.exs",
    # JSON files (markdown disabled due to compatibility issues with complex MD)
    "*.json",
    ".claude/**/*.json",
    "!.claude/session-context/**/*.json",
    ".aiad/**/*.json",
    "priv/repo/**/*.json",
    "priv/static/**/*.json",
    "priv/glossary/**/*.json"
  ],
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
