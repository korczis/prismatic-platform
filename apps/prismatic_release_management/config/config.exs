import Config

config :prismatic_release_management,
  quality_gates: [
    strict_mode: true,
    required_coverage: 80.0,
    max_warnings: 0
  ],
  git_operations: [
    require_clean_working_tree: true,
    push_after_tag: true,
    sign_tags: false
  ],
  changelog: [
    format: :markdown,
    include_authors: true,
    include_links: true
  ],
  versioning: [
    scheme: :semantic,
    prefix: "v"
  ]
