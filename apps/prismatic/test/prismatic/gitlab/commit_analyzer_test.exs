defmodule Prismatic.GitLab.CommitAnalyzerTest do
  use ExUnit.Case, async: true

  alias Prismatic.GitLab.CommitAnalyzer

  describe "parse_type/1" do
    test "parses feat" do
      assert CommitAnalyzer.parse_type("feat: add user auth") == :feat
      assert CommitAnalyzer.parse_type("feat(auth): add JWT") == :feat
    end

    test "parses fix" do
      assert CommitAnalyzer.parse_type("fix: resolve crash") == :fix
      assert CommitAnalyzer.parse_type("fix(db): connection pool") == :fix
    end

    test "parses refactor" do
      assert CommitAnalyzer.parse_type("refactor(api): simplify routes") == :refactor
    end

    test "parses test" do
      assert CommitAnalyzer.parse_type("test: add unit tests") == :test
    end

    test "parses docs" do
      assert CommitAnalyzer.parse_type("docs: update README") == :docs
    end

    test "parses perf" do
      assert CommitAnalyzer.parse_type("perf: optimize query") == :perf
    end

    test "parses chore" do
      assert CommitAnalyzer.parse_type("chore: bump deps") == :chore
    end

    test "parses ci" do
      assert CommitAnalyzer.parse_type("ci: add pipeline") == :ci
    end

    test "parses style" do
      assert CommitAnalyzer.parse_type("style: fix formatting") == :style
    end

    test "returns :other for unrecognized" do
      assert CommitAnalyzer.parse_type("random commit message") == :other
      assert CommitAnalyzer.parse_type("WIP something") == :other
    end

    test "handles breaking change marker" do
      assert CommitAnalyzer.parse_type("feat!: breaking API") == :feat
      assert CommitAnalyzer.parse_type("fix(auth)!: new auth flow") == :fix
    end
  end

  describe "parse_scope/1" do
    test "extracts scope" do
      assert CommitAnalyzer.parse_scope("feat(auth): add JWT") == "auth"
      assert CommitAnalyzer.parse_scope("fix(db): fix pool") == "db"
      assert CommitAnalyzer.parse_scope("refactor(gitlab-api): clean up") == "gitlab-api"
    end

    test "returns nil when no scope" do
      assert CommitAnalyzer.parse_scope("feat: add feature") == nil
      assert CommitAnalyzer.parse_scope("random message") == nil
    end
  end

  describe "extract_issue_references/1" do
    test "extracts bare issue reference" do
      refs = CommitAnalyzer.extract_issue_references("update auth #123 handling")
      assert length(refs) == 1
      assert hd(refs).iid == 123
      assert hd(refs).action == :references
    end

    test "extracts fixes reference" do
      refs = CommitAnalyzer.extract_issue_references("fixes #456")
      assert length(refs) == 1
      assert hd(refs).iid == 456
      assert hd(refs).action == :fixes
    end

    test "extracts closes reference" do
      refs = CommitAnalyzer.extract_issue_references("closes #789")
      assert length(refs) == 1
      assert hd(refs).iid == 789
      assert hd(refs).action == :closes
    end

    test "extracts resolves as closes" do
      refs = CommitAnalyzer.extract_issue_references("resolves #100")
      assert length(refs) == 1
      assert hd(refs).iid == 100
      assert hd(refs).action == :closes
    end

    test "extracts implements reference" do
      refs = CommitAnalyzer.extract_issue_references("implements #200")
      assert length(refs) == 1
      assert hd(refs).iid == 200
      assert hd(refs).action == :implements
    end

    test "extracts relates to reference" do
      refs = CommitAnalyzer.extract_issue_references("relates to #300")
      assert length(refs) == 1
      assert hd(refs).iid == 300
      assert hd(refs).action == :relates_to
    end

    test "extracts multiple references" do
      refs = CommitAnalyzer.extract_issue_references("fixes #10, relates to #20")
      assert length(refs) == 2
      iids = Enum.map(refs, & &1.iid)
      assert 10 in iids
      assert 20 in iids
    end

    test "deduplicates with strongest action" do
      refs = CommitAnalyzer.extract_issue_references("fixes #123 and see #123")
      assert length(refs) == 1
      assert hd(refs).action == :fixes
    end

    test "returns empty list for no references" do
      assert CommitAnalyzer.extract_issue_references("just a regular message") == []
    end

    test "case insensitive" do
      refs = CommitAnalyzer.extract_issue_references("Fixes #42")
      assert length(refs) == 1
      assert hd(refs).action == :fixes
    end
  end

  describe "breaking_change?/1" do
    test "detects BREAKING CHANGE footer" do
      assert CommitAnalyzer.breaking_change?(
               "feat: new API\n\nBREAKING CHANGE: removed old endpoint"
             )
    end

    test "detects ! in type" do
      assert CommitAnalyzer.breaking_change?("feat!: breaking change")
      assert CommitAnalyzer.breaking_change?("fix(auth)!: new auth")
    end

    test "not breaking for normal commits" do
      refute CommitAnalyzer.breaking_change?("feat: add feature")
      refute CommitAnalyzer.breaking_change?("fix(db): pool fix")
    end
  end

  describe "analyze/1" do
    test "returns complete analysis" do
      result = CommitAnalyzer.analyze("fix(auth): resolve token refresh fixes #123")

      assert result.type == :fix
      assert result.scope == "auth"
      assert length(result.issue_refs) == 1
      assert hd(result.issue_refs).iid == 123
      assert hd(result.issue_refs).action == :fixes
      refute result.breaking
    end
  end

  describe "estimate_minutes/3" do
    test "returns minimum 15 minutes" do
      assert CommitAnalyzer.estimate_minutes(0, :chore, 1) == 15
    end

    test "always returns multiples of 15" do
      for session <- [0, 5, 10, 20, 37, 61, 100],
          type <- [:feat, :fix, :refactor, :test, :docs, :perf, :chore],
          diff <- [0, 5, 25, 100, 300, 600] do
        result = CommitAnalyzer.estimate_minutes(session, type, diff)
        assert rem(result, 15) == 0, "#{result} is not divisible by 15"
        assert result >= 15, "#{result} is less than 15"
      end
    end

    test "session duration can be the dominant signal" do
      # 120 minute session with tiny diff
      result = CommitAnalyzer.estimate_minutes(120, :feat, 5)
      assert result >= 120
    end

    test "diff size can be the dominant signal" do
      # Short session with large diff
      result = CommitAnalyzer.estimate_minutes(5, :refactor, 500)
      # 90 * 1.2 = 108 → 120 (rounded to 15)
      assert result >= 105
    end

    test "type multiplier affects result" do
      docs_result = CommitAnalyzer.estimate_minutes(0, :docs, 100)
      perf_result = CommitAnalyzer.estimate_minutes(0, :perf, 100)
      # perf (1.3x) should be higher than docs (0.5x)
      assert perf_result >= docs_result
    end
  end

  describe "estimate_commit_minutes/2" do
    test "works without session context" do
      result = CommitAnalyzer.estimate_commit_minutes(:feat, 50)
      assert result >= 15
      assert rem(result, 15) == 0
    end
  end

  describe "format_duration/1" do
    test "formats minutes only" do
      assert CommitAnalyzer.format_duration(30) == "30m"
      assert CommitAnalyzer.format_duration(15) == "15m"
    end

    test "formats hours only" do
      assert CommitAnalyzer.format_duration(60) == "1h"
      assert CommitAnalyzer.format_duration(120) == "2h"
    end

    test "formats hours and minutes" do
      assert CommitAnalyzer.format_duration(90) == "1h30m"
      assert CommitAnalyzer.format_duration(150) == "2h30m"
      assert CommitAnalyzer.format_duration(75) == "1h15m"
    end

    test "formats zero" do
      assert CommitAnalyzer.format_duration(0) == "0m"
    end
  end

  describe "type_multiplier/1" do
    test "returns correct multipliers" do
      assert CommitAnalyzer.type_multiplier(:feat) == 1.0
      assert CommitAnalyzer.type_multiplier(:fix) == 0.8
      assert CommitAnalyzer.type_multiplier(:refactor) == 1.2
      assert CommitAnalyzer.type_multiplier(:perf) == 1.3
      assert CommitAnalyzer.type_multiplier(:docs) == 0.5
      assert CommitAnalyzer.type_multiplier(:chore) == 0.3
    end

    test "returns default for unknown type" do
      assert CommitAnalyzer.type_multiplier(:unknown) == 0.6
    end
  end

  describe "labels_for_type/1" do
    test "returns correct labels" do
      assert CommitAnalyzer.labels_for_type(:feat) == ["type::feature"]
      assert CommitAnalyzer.labels_for_type(:fix) == ["type::bug"]
      assert CommitAnalyzer.labels_for_type(:docs) == ["type::documentation"]
      assert CommitAnalyzer.labels_for_type(:test) == ["type::testing"]
      assert CommitAnalyzer.labels_for_type(:refactor) == ["type::refactoring"]
      assert CommitAnalyzer.labels_for_type(:perf) == ["type::performance"]
    end

    test "returns empty list for unknown" do
      assert CommitAnalyzer.labels_for_type(:other) == []
      assert CommitAnalyzer.labels_for_type(:chore) == []
    end
  end
end
