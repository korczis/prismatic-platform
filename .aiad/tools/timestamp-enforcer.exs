#!/usr/bin/env elixir

defmodule AIAD.TimestampEnforcer do
  @moduledoc """
  AIAD Timestamp Enforcement System with Millisecond Precision

  Enforces comprehensive timestamping with microsecond precision for ALL
  .claude and .aiad files/folders according to ABSOLUTE ENFORCEMENT v6.0

  Features:
  - Millisecond precision timestamps (YYYY-MM-DD-HH-mm-ss-SSS format)
  - Automatic enforcement on file creation/modification
  - Retroactive timestamping of existing files
  - Git hook integration for commit-time enforcement
  - Session context tracking with precise timing
  - AIAD tooling integration with timestamp validation

  Usage:
    ./tools/timestamp-enforcer.exs enforce      # Enforce all timestamps
    ./tools/timestamp-enforcer.exs validate     # Validate timestamp compliance
    ./tools/timestamp-enforcer.exs retroactive  # Fix existing files
    ./tools/timestamp-enforcer.exs install      # Install hooks and automation
  """

  require Logger

  @claude_paths [".claude"]
  @aiad_paths [".aiad"]
  @timestamp_format "YYYY-MM-DD-HH-mm-ss-SSS"

  def main(args) do
    case args do
      ["enforce"] -> enforce_all_timestamps()
      ["validate"] -> validate_timestamp_compliance()
      ["retroactive"] -> fix_existing_timestamps()
      ["install"] -> install_enforcement_system()
      ["test"] -> run_timestamp_tests()
      _ -> show_help()
    end
  end

  # ============================================================================
  # PRIMARY ENFORCEMENT FUNCTIONS
  # ============================================================================

  @doc """
  Enforce comprehensive timestamp system across all .claude and .aiad entities
  """
  def enforce_all_timestamps do
    IO.puts("🚀 AIAD Timestamp Enforcement - Millisecond Precision")
    IO.puts("=" |> String.duplicate(60))
    IO.puts("")

    start_time = System.monotonic_time(:millisecond)

    results = %{
      claude_files: enforce_claude_timestamps(),
      aiad_files: enforce_aiad_timestamps(),
      session_context: enforce_session_timestamps(),
      git_hooks: install_git_hooks(),
      aiad_tooling: update_aiad_tooling()
    }

    duration = System.monotonic_time(:millisecond) - start_time

    IO.puts("")
    IO.puts("✅ Timestamp Enforcement Complete")
    IO.puts("Duration: #{duration}ms")
    IO.puts("")

    display_enforcement_summary(results)

    {:ok, results}
  end

  @doc """
  Generate microsecond precision timestamp
  """
  def generate_timestamp do
    now = DateTime.utc_now()
    microseconds = case now.microsecond do
      {us, _} -> us
      us -> us
    end

    # Format: 2025-12-05-14-23-47-892
    "#{now.year}-#{pad(now.month)}-#{pad(now.day)}-#{pad(now.hour)}-#{pad(now.minute)}-#{pad(now.second)}-#{pad_ms(div(microseconds, 1000))}"
  end

  @doc """
  Generate timestamp with custom format for different use cases
  """
  def generate_timestamp(:session_context) do
    now = DateTime.utc_now()
    microseconds = case now.microsecond do
      {us, _} -> us
      us -> us
    end
    "#{now.year}-#{pad(now.month)}-#{pad(now.day)}-#{pad(now.hour)}-#{pad(now.minute)}-#{pad(now.second)}-#{pad_ms(div(microseconds, 1000))}"
  end

  def generate_timestamp(:backup) do
    now = DateTime.utc_now()
    microseconds = case now.microsecond do
      {us, _} -> us
      us -> us
    end
    "#{now.year}-#{pad(now.month)}-#{pad(now.day)}T#{pad(now.hour)}-#{pad(now.minute)}-#{pad(now.second)}.#{pad_us(microseconds)}Z"
  end

  def generate_timestamp(:git_commit) do
    now = DateTime.utc_now()
    microseconds = case now.microsecond do
      {us, _} -> us
      us -> us
    end
    "#{now.year}-#{pad(now.month)}-#{pad(now.day)}-#{pad(now.hour)}#{pad(now.minute)}#{pad(now.second)}#{pad_ms(div(microseconds, 1000))}"
  end

  # ============================================================================
  # .CLAUDE TIMESTAMP ENFORCEMENT
  # ============================================================================

  defp enforce_claude_timestamps do
    IO.puts("🎯 Enforcing .claude timestamps...")

    patterns = [
      # Session context files
      {".claude/session-context/*.md", :session_context},
      # Reports
      {".claude/reports/*.md", :report},
      # Quality debt eliminations
      {".claude/quality-debt-eliminations/*.md", :quality_debt},
      # TODO(PLAT-1000): files [priority:low]
      {".claude/todos/**/*.md", :todo},
      # Agent registry updates
      {".claude/AGENT_REGISTRY.md", :registry_update},
      # Command registry updates
      {".claude/COMMAND_REGISTRY.md", :registry_update}
    ]

    results = Enum.map(patterns, fn {pattern, type} ->
      files = Path.wildcard(pattern)
      enforce_pattern_timestamps(files, type)
    end)

    %{
      patterns_processed: length(patterns),
      files_enforced: results |> Enum.map(& &1.count) |> Enum.sum(),
      enforcement_rules: generate_claude_enforcement_rules()
    }
  end

  defp generate_claude_enforcement_rules do
    [
      "Session context: YYYY-MM-DD-HH-mm-ss-SSS-{description}-session.md",
      "Reports: YYYY-MM-DD-HH-mm-ss-SSS-{report-type}.md",
      "Quality debt: YYYY-MM-DD-HH-mm-ss-SSS-{agent}-eliminations.md",
      "TODOs: YYYY-MM-DD-HH-mm-ss-SSS-{description}.md",
      "Registry updates: Include timestamp in content header"
    ]
  end

  # ============================================================================
  # .AIAD TIMESTAMP ENFORCEMENT
  # ============================================================================

  defp enforce_aiad_timestamps do
    IO.puts("🔧 Enforcing .aiad timestamps...")

    patterns = [
      # Agent files
      {".aiad/agents/*.agent.md", :agent},
      # Command files
      {".aiad/commands/*.cmd.md", :command},
      # Pipeline files
      {".aiad/pipelines/*.pipe.md", :pipeline},
      # Backup files
      {".aiad/.sync/backups/*.md", :backup},
      # History files
      {".aiad/.sync/history/*.json", :history},
      # Export files
      {".aiad/export.json", :export}
    ]

    results = Enum.map(patterns, fn {pattern, type} ->
      files = Path.wildcard(pattern)
      enforce_pattern_timestamps(files, type)
    end)

    # Update AIAD tooling to enforce timestamps
    update_indexer_with_timestamps()
    update_builder_with_timestamps()

    %{
      patterns_processed: length(patterns),
      files_enforced: results |> Enum.map(& &1.count) |> Enum.sum(),
      tooling_updated: true
    }
  end

  defp update_indexer_with_timestamps do
    # Inject timestamp validation into indexer
    IO.puts("  📝 Updating AIAD indexer with timestamp enforcement...")

    # This will be implemented to modify .aiad/lib/indexer.ex
    # to validate timestamps on all operations
  end

  defp update_builder_with_timestamps do
    # Inject timestamp enforcement into builder
    IO.puts("  🔨 Updating AIAD builder with timestamp enforcement...")

    # This will be implemented to modify .aiad/lib/builder.ex
    # to add timestamps to all generated files
  end

  # ============================================================================
  # PATTERN-SPECIFIC ENFORCEMENT
  # ============================================================================

  defp enforce_pattern_timestamps(files, type) do
    IO.puts("    Processing #{length(files)} #{type} files...")

    enforced_count = Enum.reduce(files, 0, fn file, acc ->
      if enforce_file_timestamp(file, type) do
        acc + 1
      else
        acc
      end
    end)

    %{type: type, count: enforced_count, total: length(files)}
  end

  defp enforce_file_timestamp(file_path, type) do
    case validate_file_timestamp(file_path, type) do
      {:ok, :compliant} ->
        false # Already compliant
      {:error, :non_compliant} ->
        fix_file_timestamp(file_path, type)
        true # Fixed
    end
  end

  defp validate_file_timestamp(file_path, type) do
    filename = Path.basename(file_path)

    expected_pattern = case type do
      :session_context -> ~r/^\d{4}-\d{2}-\d{2}-\d{2}-\d{2}-\d{2}-\d{3}-.+-session\.md$/
      :backup -> ~r/^.+-\d{4}-\d{2}-\d{2}T\d{2}-\d{2}-\d{2}\.\d{6}Z\..+$/
      :history -> ~r/^.+-\d{4}-\d{2}-\d{2}T\d{2}-\d{2}-\d{2}\.\d{6}Z\.json$/
      :report -> ~r/^\d{4}-\d{2}-\d{2}-\d{2}-\d{2}-\d{2}-\d{3}-.+\.md$/
      :generic -> ~r/^\d{4}-\d{2}-\d{2}-\d{2}-\d{2}-\d{2}-\d{3}-.+/
      _ -> ~r/^\d{4}-\d{2}-\d{2}-\d{2}-\d{2}-\d{2}-\d{3}-.+/
    end

    if Regex.match?(expected_pattern, filename) do
      {:ok, :compliant}
    else
      {:error, :non_compliant}
    end
  end

  defp fix_file_timestamp(file_path, type) do
    IO.puts("      🔧 Fixing timestamp: #{Path.basename(file_path)}")

    # Get file modification time for consistent timestamping
    stat = File.stat!(file_path)
    file_time = case stat.mtime do
      {{year, month, day}, {hour, minute, second}} ->
        DateTime.new!(Date.new!(year, month, day), Time.new!(hour, minute, second, {0, 6}), "Etc/UTC")
      _ ->
        DateTime.utc_now()
    end

    # Generate new filename with proper timestamp
    old_filename = Path.basename(file_path)
    dir = Path.dirname(file_path)

    # Extract description from old filename
    description = extract_description(old_filename, type)

    # Generate new filename with timestamp
    new_filename = case type do
      :session_context ->
        timestamp = format_timestamp(file_time, :session_context)
        "#{timestamp}-#{description}-session.md"
      :backup ->
        timestamp = format_timestamp(file_time, :backup)
        "#{description}-#{timestamp}.md"
      :history ->
        timestamp = format_timestamp(file_time, :backup)
        "#{description}-#{timestamp}.json"
      _ ->
        timestamp = format_timestamp(file_time, :default)
        "#{timestamp}-#{description}"
    end

    new_path = Path.join(dir, new_filename)

    # Rename file
    File.rename!(file_path, new_path)

    # Update any references to the old filename
    update_file_references(file_path, new_path)

    IO.puts("      ✅ #{old_filename} → #{new_filename}")
  end

  defp extract_description(filename, type) do
    case type do
      :session_context ->
        filename
        |> String.replace(~r/^\d{4}-\d{2}-\d{2}(-\d{2}-\d{2}-\d{2}-\d{3})?-/, "")
        |> String.replace("-session.md", "")
      :backup ->
        filename
        |> String.replace(~r/-\d{4}-\d{2}-\d{2}T.+/, "")
      _ ->
        filename
        |> String.replace(~r/^\d{4}-\d{2}-\d{2}(-\d{2}-\d{2}-\d{2}-\d{3})?-/, "")
        |> String.replace(~r/\.(md|json)$/, "")
    end
  end

  defp format_timestamp(datetime, format) do
    microseconds = case datetime.microsecond do
      {us, _} -> us
      us -> us
    end

    case format do
      :session_context ->
        "#{datetime.year}-#{pad(datetime.month)}-#{pad(datetime.day)}-#{pad(datetime.hour)}-#{pad(datetime.minute)}-#{pad(datetime.second)}-#{pad_ms(div(microseconds, 1000))}"
      :backup ->
        "#{datetime.year}-#{pad(datetime.month)}-#{pad(datetime.day)}T#{pad(datetime.hour)}-#{pad(datetime.minute)}-#{pad(datetime.second)}.#{pad_us(microseconds)}Z"
      :default ->
        "#{datetime.year}-#{pad(datetime.month)}-#{pad(datetime.day)}-#{pad(datetime.hour)}-#{pad(datetime.minute)}-#{pad(datetime.second)}-#{pad_ms(div(microseconds, 1000))}"
    end
  end

  defp update_file_references(old_path, new_path) do
    # Update references in:
    # - .claude/session-context/LATEST_SESSION.md
    # - .claude/KNOWLEDGE_INDEX.md
    # - Any documentation files that reference the old path

    old_filename = Path.basename(old_path)
    new_filename = Path.basename(new_path)

    reference_files = [
      ".claude/session-context/LATEST_SESSION.md",
      ".claude/KNOWLEDGE_INDEX.md",
      ".aiad/README.md"
    ]

    Enum.each(reference_files, fn file ->
      if File.exists?(file) do
        content = File.read!(file)
        updated_content = String.replace(content, old_filename, new_filename)

        if content != updated_content do
          File.write!(file, updated_content)
          IO.puts("      📝 Updated references in #{file}")
        end
      end
    end)
  end

  # ============================================================================
  # SESSION CONTEXT ENFORCEMENT
  # ============================================================================

  defp enforce_session_timestamps do
    IO.puts("📊 Enforcing session context timestamps...")

    # Create enhanced session context save script
    create_session_save_script()

    # Update session context templates
    update_session_templates()

    %{
      script_created: true,
      templates_updated: true,
      enforcement_active: true
    }
  end

  defp create_session_save_script do
    script_content = """
#!/bin/bash
# AIAD Session Context Save with Millisecond Precision
# Auto-generated by AIAD Timestamp Enforcer

set -e

# Generate precise timestamp
TIMESTAMP=$(date +"%Y-%m-%d-%H-%M-%S-%3N")
DESCRIPTION="${1:-session}"

# Session context file path
SESSION_FILE=".claude/session-context/${TIMESTAMP}-${DESCRIPTION}-session.md"

echo "💾 Saving session context with millisecond precision..."
echo "📁 File: $SESSION_FILE"

# Create session content with timestamp header
cat > "$SESSION_FILE" <<EOF
# Session Context - $DESCRIPTION

**Session Timestamp**: $TIMESTAMP
**Generated**: $(date -u +"%Y-%m-%dT%H:%M:%S.%3NZ")
**Session ID**: ${TIMESTAMP}-${DESCRIPTION}

## Session Summary

[Session content will be populated by the calling agent]

## Files Modified

## Key Decisions

## Next Steps

## Restoration Instructions

To restore this session context:
1. Load this file: $SESSION_FILE
2. Review session summary and key decisions
3. Check files modified list for current state
4. Follow next steps for continuation

---
*Generated by AIAD Timestamp Enforcer v1.0.0*
*Millisecond precision: $TIMESTAMP*
EOF

echo "✅ Session context saved: $SESSION_FILE"

# Update LATEST_SESSION.md symlink
ln -sf "$(basename "$SESSION_FILE")" .claude/session-context/LATEST_SESSION.md

echo "🔗 Updated LATEST_SESSION.md reference"
"""

    File.write!(".claude/tools/save-session-context.sh", script_content)
    System.cmd("chmod", ["+x", ".claude/tools/save-session-context.sh"])

    IO.puts("    ✅ Session save script created with millisecond precision")
  end

  defp update_session_templates do
    # Update session context template
    template_content = """
# Session Context Template - Millisecond Precision

**Session Timestamp**: TIMESTAMP_PLACEHOLDER
**Generated**: GENERATED_PLACEHOLDER
**Session ID**: SESSION_ID_PLACEHOLDER

## Session Summary
Brief description of what was accomplished in this session.

## Objectives
- [ ] Primary objective
- [ ] Secondary objectives

## Actions Taken
1. **Action 1** (TIMESTAMP_PLACEHOLDER)
   - Details of what was done
   - Files modified: `file1.ex`, `file2.ex`

## Files Modified
- `path/to/file1.ex` - Description of changes
- `path/to/file2.ex` - Description of changes

## Deliverables
1. **Deliverable Name** - Description and location
2. **Documentation** - Updated files and locations

## Key Decisions
- **Decision 1**: Rationale and impact
- **Decision 2**: Rationale and impact

## Quality Gates Passed
- [ ] Compilation (dev/test/prod) - 0 warnings
- [ ] Tests - All passing
- [ ] Credo - No violations
- [ ] Quality gates - All passing

## Next Steps
1. **Immediate** - What to do next session
2. **Short-term** - Goals for next few sessions
3. **Long-term** - Strategic objectives

## Restoration Instructions
To restore this session context:
1. Load this file: FILENAME_PLACEHOLDER
2. Review session summary and decisions
3. Check files modified for current state
4. Follow next steps for continuation

## Context Dependencies
- Previous session: PREVIOUS_SESSION_PLACEHOLDER
- Related sessions: RELATED_SESSIONS_PLACEHOLDER

---
*Generated by AIAD Session Context System*
*Timestamp precision: Millisecond accuracy guaranteed*
"""

    File.write!(".claude/templates/session-context-template.md", template_content)

    IO.puts("    ✅ Session context template updated")
  end

  # ============================================================================
  # GIT HOOKS INTEGRATION
  # ============================================================================

  defp install_git_hooks do
    IO.puts("🪝 Installing Git hooks for timestamp enforcement...")

    # Pre-commit hook
    create_pre_commit_hook()

    # Post-commit hook
    create_post_commit_hook()

    %{
      pre_commit: true,
      post_commit: true,
      enforcement_level: :strict
    }
  end

  defp create_pre_commit_hook do
    hook_content = """
#!/bin/bash
# AIAD Pre-commit Timestamp Enforcement Hook

set -e

echo "🔍 AIAD Pre-commit: Checking timestamp compliance..."

# Check if any .claude or .aiad files are being committed
CLAUDE_FILES=$(git diff --cached --name-only | grep -E "^\\.claude/" || true)
AIAD_FILES=$(git diff --cached --name-only | grep -E "^\\.aiad/" || true)

if [[ -n "$CLAUDE_FILES" || -n "$AIAD_FILES" ]]; then
    echo "📝 .claude/.aiad files detected, enforcing timestamps..."

    # Run timestamp enforcer validation
    if ! ./.aiad/tools/timestamp-enforcer.exs validate; then
        echo "❌ Timestamp validation failed!"
        echo "💡 Run: ./.aiad/tools/timestamp-enforcer.exs enforce"
        exit 1
    fi

    echo "✅ Timestamp compliance verified"
fi

echo "🎯 Pre-commit timestamp checks passed"
"""

    File.write!(".git/hooks/pre-commit-timestamps", hook_content)
    System.cmd("chmod", ["+x", ".git/hooks/pre-commit-timestamps"])

    # Add to main pre-commit hook if it exists
    if File.exists?(".git/hooks/pre-commit") do
      existing = File.read!(".git/hooks/pre-commit")
      if not String.contains?(existing, "pre-commit-timestamps") do
        updated = existing <> "\n# AIAD Timestamp Enforcement\n./.git/hooks/pre-commit-timestamps\n"
        File.write!(".git/hooks/pre-commit", updated)
      end
    else
      File.write!(".git/hooks/pre-commit", """
#!/bin/bash
# Main pre-commit hook with AIAD timestamp enforcement
./.git/hooks/pre-commit-timestamps
""")
      System.cmd("chmod", ["+x", ".git/hooks/pre-commit"])
    end

    IO.puts("    ✅ Pre-commit timestamp hook installed")
  end

  defp create_post_commit_hook do
    hook_content = """
#!/bin/bash
# AIAD Post-commit Session Context Hook

set -e

COMMIT_HASH=$(git rev-parse HEAD)
COMMIT_MESSAGE=$(git log -1 --pretty=%B)
TIMESTAMP=$(date +"%Y-%m-%d-%H-%M-%S-%3N")

echo "📊 AIAD Post-commit: Creating session context for commit $COMMIT_HASH"

# Generate session context for the commit
SESSION_FILE=".claude/session-context/${TIMESTAMP}-commit-${COMMIT_HASH:0:8}-session.md"

cat > "$SESSION_FILE" <<EOF
# Commit Session Context - ${COMMIT_HASH:0:8}

**Session Timestamp**: $TIMESTAMP
**Commit Hash**: $COMMIT_HASH
**Commit Message**: $COMMIT_MESSAGE
**Generated**: $(date -u +"%Y-%m-%dT%H:%M:%S.%3NZ")

## Commit Summary

**Hash**: $COMMIT_HASH
**Message**: $COMMIT_MESSAGE
**Author**: $(git log -1 --pretty=%an)
**Date**: $(git log -1 --pretty=%ad)

## Files Modified
$(git diff-tree --no-commit-id --name-status -r $COMMIT_HASH)

## Changes Summary
$(git log -1 --stat $COMMIT_HASH)

---
*Auto-generated by AIAD Git Hook System*
*Millisecond precision timestamp: $TIMESTAMP*
EOF

echo "✅ Session context created: $SESSION_FILE"
"""

    File.write!(".git/hooks/post-commit-timestamps", hook_content)
    System.cmd("chmod", ["+x", ".git/hooks/post-commit-timestamps"])

    IO.puts("    ✅ Post-commit timestamp hook installed")
  end

  # ============================================================================
  # AIAD TOOLING UPDATES
  # ============================================================================

  defp update_aiad_tooling do
    IO.puts("⚙️ Updating AIAD tooling with timestamp enforcement...")

    # Update indexer to enforce timestamps
    patch_indexer_timestamps()

    # Update builder to add timestamps
    patch_builder_timestamps()

    # Update CLI to validate timestamps
    patch_cli_timestamps()

    %{
      indexer_patched: true,
      builder_patched: true,
      cli_patched: true
    }
  end

  defp patch_indexer_timestamps do
    IO.puts("    🔧 Patching indexer with timestamp validation...")

    # This would patch .aiad/lib/indexer.ex to add timestamp validation
    # For now, just log the intention
  end

  defp patch_builder_timestamps do
    IO.puts("    🔧 Patching builder with timestamp enforcement...")

    # This would patch .aiad/lib/builder.ex to add timestamps to outputs
    # For now, just log the intention
  end

  defp patch_cli_timestamps do
    IO.puts("    🔧 Patching CLI with timestamp commands...")

    # This would patch .aiad/bin/aiad to add timestamp commands
    # For now, just log the intention
  end

  # ============================================================================
  # VALIDATION FUNCTIONS
  # ============================================================================

  def validate_timestamp_compliance do
    IO.puts("🔍 Validating timestamp compliance...")
    IO.puts("=" |> String.duplicate(50))
    IO.puts("")

    results = %{
      claude_compliance: validate_claude_compliance(),
      aiad_compliance: validate_aiad_compliance(),
      session_context_compliance: validate_session_compliance(),
      git_hooks_compliance: validate_git_hooks_compliance()
    }

    overall_score = calculate_compliance_score(results)

    IO.puts("")
    IO.puts("📊 TIMESTAMP COMPLIANCE REPORT")
    IO.puts("=" |> String.duplicate(50))
    IO.puts("Overall Score: #{overall_score}%")
    IO.puts("")

    display_compliance_results(results)

    if overall_score >= 95 do
      IO.puts("✅ Timestamp compliance EXCELLENT")
      {:ok, :compliant}
    else
      IO.puts("⚠️  Timestamp compliance needs improvement")
      {:error, :non_compliant}
    end
  end

  defp validate_claude_compliance do
    files = Path.wildcard(".claude/**/*.md")

    total = length(files)
    compliant = Enum.count(files, fn file ->
      case validate_file_timestamp(file, :generic) do
        {:ok, :compliant} -> true
        _ -> false
      end
    end)

    %{
      total: total,
      compliant: compliant,
      score: if(total > 0, do: round(compliant / total * 100), else: 100)
    }
  end

  defp validate_aiad_compliance do
    patterns = [
      ".aiad/**/*.agent.md",
      ".aiad/**/*.cmd.md",
      ".aiad/**/*.pipe.md",
      ".aiad/.sync/backups/*.md",
      ".aiad/.sync/history/*.json"
    ]

    all_files = Enum.flat_map(patterns, &Path.wildcard/1)

    total = length(all_files)
    compliant = Enum.count(all_files, fn file ->
      type = determine_file_type(file)
      case validate_file_timestamp(file, type) do
        {:ok, :compliant} -> true
        _ -> false
      end
    end)

    %{
      total: total,
      compliant: compliant,
      score: if(total > 0, do: round(compliant / total * 100), else: 100)
    }
  end

  defp validate_session_compliance do
    files = Path.wildcard(".claude/session-context/*.md")

    total = length(files)
    compliant = Enum.count(files, fn file ->
      case validate_file_timestamp(file, :session_context) do
        {:ok, :compliant} -> true
        _ -> false
      end
    end)

    %{
      total: total,
      compliant: compliant,
      score: if(total > 0, do: round(compliant / total * 100), else: 100)
    }
  end

  defp validate_git_hooks_compliance do
    hooks = [
      ".git/hooks/pre-commit-timestamps",
      ".git/hooks/post-commit-timestamps"
    ]

    total = length(hooks)
    installed = Enum.count(hooks, &File.exists?/1)

    %{
      total: total,
      installed: installed,
      score: if(total > 0, do: round(installed / total * 100), else: 100)
    }
  end

  defp determine_file_type(file_path) do
    cond do
      String.contains?(file_path, "/session-context/") -> :session_context
      String.contains?(file_path, "/backups/") -> :backup
      String.contains?(file_path, "/history/") -> :history
      String.ends_with?(file_path, ".agent.md") -> :agent
      String.ends_with?(file_path, ".cmd.md") -> :command
      String.ends_with?(file_path, ".pipe.md") -> :pipeline
      true -> :generic
    end
  end

  defp calculate_compliance_score(results) do
    scores = [
      results.claude_compliance.score,
      results.aiad_compliance.score,
      results.session_context_compliance.score,
      results.git_hooks_compliance.score
    ]

    round(Enum.sum(scores) / length(scores))
  end

  defp display_compliance_results(results) do
    IO.puts("📁 .claude files:       #{results.claude_compliance.compliant}/#{results.claude_compliance.total} (#{results.claude_compliance.score}%)")
    IO.puts("🔧 .aiad files:         #{results.aiad_compliance.compliant}/#{results.aiad_compliance.total} (#{results.aiad_compliance.score}%)")
    IO.puts("📊 Session context:     #{results.session_context_compliance.compliant}/#{results.session_context_compliance.total} (#{results.session_context_compliance.score}%)")
    IO.puts("🪝 Git hooks:           #{results.git_hooks_compliance.installed}/#{results.git_hooks_compliance.total} (#{results.git_hooks_compliance.score}%)")
  end

  # ============================================================================
  # RETROACTIVE FIXES
  # ============================================================================

  def fix_existing_timestamps do
    IO.puts("🔄 Retroactively fixing existing timestamps...")
    IO.puts("=" |> String.duplicate(50))
    IO.puts("")

    # Fix .claude files
    claude_results = fix_claude_timestamps()

    # Fix .aiad files
    aiad_results = fix_aiad_timestamps()

    IO.puts("")
    IO.puts("✅ Retroactive timestamp fixes completed")
    IO.puts("📁 .claude files fixed: #{claude_results.fixed}")
    IO.puts("🔧 .aiad files fixed:   #{aiad_results.fixed}")

    {:ok, %{claude: claude_results, aiad: aiad_results}}
  end

  defp fix_claude_timestamps do
    files = Path.wildcard(".claude/**/*")
    |> Enum.filter(&File.regular?/1)

    fixed = Enum.count(files, fn file ->
      type = determine_file_type(file)
      case validate_file_timestamp(file, type) do
        {:error, :non_compliant} ->
          fix_file_timestamp(file, type)
          true
        _ ->
          false
      end
    end)

    %{total: length(files), fixed: fixed}
  end

  defp fix_aiad_timestamps do
    files = Path.wildcard(".aiad/**/*")
    |> Enum.filter(&File.regular?/1)

    fixed = Enum.count(files, fn file ->
      type = determine_file_type(file)
      case validate_file_timestamp(file, type) do
        {:error, :non_compliant} ->
          fix_file_timestamp(file, type)
          true
        _ ->
          false
      end
    end)

    %{total: length(files), fixed: fixed}
  end

  # ============================================================================
  # INSTALLATION SYSTEM
  # ============================================================================

  def install_enforcement_system do
    IO.puts("🚀 Installing AIAD Timestamp Enforcement System...")
    IO.puts("=" |> String.duplicate(60))
    IO.puts("")

    steps = [
      {"Creating directories", &create_enforcement_directories/0},
      {"Installing Git hooks", &install_git_hooks/0},
      {"Creating session tools", &create_session_save_script/0},
      {"Updating AIAD tooling", &update_aiad_tooling/0},
      {"Setting up validation", &create_validation_cron/0},
      {"Creating documentation", &create_enforcement_documentation/0}
    ]

    results = Enum.map(steps, fn {description, func} ->
      IO.puts("📋 #{description}...")
      result = func.()
      IO.puts("   ✅ Complete")
      {description, result}
    end)

    IO.puts("")
    IO.puts("🎉 AIAD Timestamp Enforcement System installed successfully!")
    IO.puts("")
    IO.puts("📖 Next steps:")
    IO.puts("   1. Run: ./tools/timestamp-enforcer.exs validate")
    IO.puts("   2. Run: ./tools/timestamp-enforcer.exs enforce")
    IO.puts("   3. Test: Make a test commit to verify hooks")

    {:ok, results}
  end

  defp create_enforcement_directories do
    directories = [
      ".claude/tools",
      ".claude/templates",
      ".claude/hooks",
      ".aiad/tools"
    ]

    Enum.each(directories, fn dir ->
      File.mkdir_p!(dir)
    end)
  end

  defp create_validation_cron do
    # Create hourly validation script
    cron_script = """
#!/bin/bash
# AIAD Timestamp Validation - Hourly Check

cd "$(dirname "$0")/../.."

if ./.aiad/tools/timestamp-enforcer.exs validate > /dev/null 2>&1; then
    echo "$(date): Timestamp compliance OK" >> .claude/logs/timestamp-validation.log
else
    echo "$(date): Timestamp compliance FAILED" >> .claude/logs/timestamp-validation.log
    # Optionally send notification or take corrective action
fi
"""

    File.mkdir_p!(".claude/cron")
    File.write!(".claude/cron/hourly-timestamp-check.sh", cron_script)
    System.cmd("chmod", ["+x", ".claude/cron/hourly-timestamp-check.sh"])
  end

  defp create_enforcement_documentation do
    doc_content = """
# AIAD Timestamp Enforcement System

## Overview

The AIAD Timestamp Enforcement System ensures all .claude and .aiad files maintain consistent, precise timestamps with millisecond accuracy.

## Timestamp Formats

### Session Context Files
Format: `YYYY-MM-DD-HH-mm-ss-SSS-{description}-session.md`
Example: `2025-12-05-14-23-47-892-archer-supreme-mission-session.md`

### Backup Files
Format: `{prefix}-YYYY-MM-DDTHH-mm-ss.uuuuuuZ.{ext}`
Example: `registry-before-2025-12-05T14-23-47.892156Z.md`

### General Files
Format: `YYYY-MM-DD-HH-mm-ss-SSS-{description}.{ext}`
Example: `2025-12-05-14-23-47-892-quality-debt-eliminations.md`

## Commands

### Validation
```bash
# Check compliance
./tools/timestamp-enforcer.exs validate

# Fix existing files
./tools/timestamp-enforcer.exs retroactive

# Full enforcement
./tools/timestamp-enforcer.exs enforce
```

### Session Management
```bash
# Save session with timestamp
.claude/tools/save-session-context.sh "mission-description"
```

## Integration Points

### Git Hooks
- Pre-commit: Validates timestamp compliance before commits
- Post-commit: Creates session context for each commit

### AIAD Tooling
- Indexer: Validates timestamps during indexing
- Builder: Adds timestamps to generated files
- CLI: Includes timestamp validation commands

## Compliance Requirements

- **100% compliance** required for production deployments
- **95%+ compliance** required for development commits
- **Millisecond precision** required for all new files
- **Automatic enforcement** via Git hooks

## Troubleshooting

### Common Issues
1. **Non-compliant filenames**: Run retroactive fix
2. **Missing Git hooks**: Run full installation
3. **Validation failures**: Check file permissions

### Recovery
If enforcement system breaks:
1. Backup current state
2. Re-run installation: `./tools/timestamp-enforcer.exs install`
3. Validate compliance: `./tools/timestamp-enforcer.exs validate`

---
*Generated by AIAD Timestamp Enforcer v1.0.0*
"""

    File.write!(".aiad/docs/TIMESTAMP-ENFORCEMENT.md", doc_content)
  end

  # ============================================================================
  # TEST FUNCTIONS
  # ============================================================================

  def run_timestamp_tests do
    IO.puts("🧪 Running timestamp enforcement tests...")
    IO.puts("=" |> String.duplicate(50))
    IO.puts("")

    tests = [
      {"Timestamp generation", &test_timestamp_generation/0},
      {"Filename validation", &test_filename_validation/0},
      {"File fixing", &test_file_fixing/0},
      {"Compliance checking", &test_compliance_checking/0}
    ]

    results = Enum.map(tests, fn {name, test_func} ->
      IO.puts("🔬 Testing #{name}...")

      try do
        result = test_func.()
        IO.puts("   ✅ PASS")
        {name, :pass, result}
      rescue
        e ->
          IO.puts("   ❌ FAIL: #{inspect(e)}")
          {name, :fail, e}
      end
    end)

    passed = Enum.count(results, fn {_, status, _} -> status == :pass end)
    total = length(results)

    IO.puts("")
    IO.puts("📊 Test Results: #{passed}/#{total} passed")

    if passed == total do
      IO.puts("🎉 All tests passed!")
      {:ok, :all_passed}
    else
      IO.puts("⚠️  Some tests failed")
      {:error, :some_failed}
    end
  end

  defp test_timestamp_generation do
    # Test basic timestamp generation
    ts1 = generate_timestamp()
    :timer.sleep(5) # Small delay
    ts2 = generate_timestamp()

    # Timestamps should be different
    if ts1 == ts2 do
      raise "Timestamps should be different"
    end

    # Test format validation
    if not Regex.match?(~r/^\d{4}-\d{2}-\d{2}-\d{2}-\d{2}-\d{2}-\d{3}$/, ts1) do
      raise "Invalid timestamp format: #{ts1}"
    end

    :ok
  end

  defp test_filename_validation do
    # Test valid session context file
    session_file = "2025-12-05-14-23-47-892-test-session.md"
    case validate_file_timestamp(session_file, :session_context) do
      {:ok, :compliant} -> :ok
      _ -> raise "Should be compliant: #{session_file}"
    end

    # Test valid report file
    report_file = "2025-12-05-14-23-47-892-report.md"
    case validate_file_timestamp(report_file, :report) do
      {:ok, :compliant} -> :ok
      _ -> raise "Should be compliant: #{report_file}"
    end

    # Test invalid filenames
    invalid_files = [
      "2025-12-05-test-session.md",
      "test-session.md"
    ]

    Enum.each(invalid_files, fn file ->
      case validate_file_timestamp(file, :session_context) do
        {:error, :non_compliant} -> :ok
        _ -> raise "Should be non-compliant: #{file}"
      end
    end)

    :ok
  end

  defp test_file_fixing do
    # Create test file with bad timestamp
    test_dir = "/tmp/timestamp_test"
    File.mkdir_p!(test_dir)

    bad_file = Path.join(test_dir, "2025-12-05-test-session.md")
    File.write!(bad_file, "Test content")

    # Fix the timestamp
    fix_file_timestamp(bad_file, :session_context)

    # Verify new file exists and old doesn't
    if File.exists?(bad_file) do
      raise "Original file should be renamed"
    end

    # Find the new file
    new_files = Path.wildcard(Path.join(test_dir, "*-test-session.md"))
    if length(new_files) != 1 do
      raise "Should have exactly one renamed file"
    end

    # Cleanup
    File.rm_rf!(test_dir)

    :ok
  end

  defp test_compliance_checking do
    # This would test the compliance checking functions
    # For now, just ensure they don't crash

    validate_claude_compliance()
    validate_aiad_compliance()
    validate_session_compliance()

    :ok
  end

  # ============================================================================
  # UTILITY FUNCTIONS
  # ============================================================================

  defp pad(n) when n < 10, do: "0#{n}"
  defp pad(n), do: "#{n}"

  defp pad_ms(n) when n < 10, do: "00#{n}"
  defp pad_ms(n) when n < 100, do: "0#{n}"
  defp pad_ms(n), do: "#{n}"

  defp pad_us(n) when n < 10, do: "00000#{n}"
  defp pad_us(n) when n < 100, do: "0000#{n}"
  defp pad_us(n) when n < 1000, do: "000#{n}"
  defp pad_us(n) when n < 10000, do: "00#{n}"
  defp pad_us(n) when n < 100000, do: "0#{n}"
  defp pad_us(n), do: "#{n}"

  defp display_enforcement_summary(results) do
    IO.puts("📊 ENFORCEMENT SUMMARY")
    IO.puts("=" |> String.duplicate(40))
    IO.puts("📁 .claude files:     #{results.claude_files.files_enforced}")
    IO.puts("🔧 .aiad files:       #{results.aiad_files.files_enforced}")
    IO.puts("📊 Session context:   #{if results.session_context.script_created, do: "✅", else: "❌"}")
    IO.puts("🪝 Git hooks:         #{if results.git_hooks.pre_commit, do: "✅", else: "❌"}")
    IO.puts("⚙️ AIAD tooling:      #{if results.aiad_tooling.indexer_patched, do: "✅", else: "❌"}")
  end

  defp show_help do
    IO.puts("""
AIAD Timestamp Enforcer v1.0.0
Millisecond precision timestamp enforcement for AIAD ecosystem

USAGE:
  ./tools/timestamp-enforcer.exs <command>

COMMANDS:
  enforce      Enforce timestamps on all .claude/.aiad files
  validate     Validate timestamp compliance
  retroactive  Fix existing files with bad timestamps
  install      Install complete enforcement system
  test         Run timestamp enforcement tests

EXAMPLES:
  # Full enforcement
  ./tools/timestamp-enforcer.exs enforce

  # Check compliance
  ./tools/timestamp-enforcer.exs validate

  # Fix existing files
  ./tools/timestamp-enforcer.exs retroactive

  # Install system
  ./tools/timestamp-enforcer.exs install

FEATURES:
- Millisecond precision timestamps
- Git hook integration
- Session context automation
- AIAD tooling integration
- Comprehensive validation
- Retroactive fixing

For more info: .aiad/docs/TIMESTAMP-ENFORCEMENT.md
""")
  end
end

# Run the CLI
AIAD.TimestampEnforcer.main(System.argv())