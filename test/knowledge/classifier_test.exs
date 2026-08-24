defmodule Knowledge.ClassifierTest do
  use ExUnit.Case, async: true

  alias Knowledge.Classifier

  describe "classify/1 path rules" do
    test "ADR paths classify as :adr" do
      assert Classifier.classify("docs/adrs/adr-0001-foo.md") == {:adr, :adr}
      assert Classifier.classify("docs/architecture/decisions/ADR-015-foo.md") == {:adr, :adr}
    end

    test "policy paths classify as :policy" do
      assert Classifier.classify(".aiad/policies/zero-runtime-error-prevention.policy.md") ==
               {:policy, :policy}
    end

    test "app README classifies as component documentation" do
      assert Classifier.classify("apps/prismatic_web/README.md") ==
               {:overview, :component_documentation}
    end

    test "app docs classify as component documentation" do
      assert Classifier.classify("apps/prismatic_web/docs/architecture.md") ==
               {:guide, :component_documentation}
    end

    test "root README classifies as :overview" do
      assert Classifier.classify("README.md") == {:overview, :overview}
    end

    test "unmatched paths classify as :unknown rather than guessing" do
      assert Classifier.classify("random/nested/path/file.md") == {:unknown, :document}
    end

    test "first matching rule wins (priority order)" do
      # docs/architecture/decisions/ must classify as :adr, not :architecture,
      # even though both regexes could match a path under docs/architecture/.
      assert Classifier.classify("docs/architecture/decisions/ADR-001-x.md") == {:adr, :adr}
    end
  end

  describe "status/2" do
    test "resolves accepted status from bold-line metadata" do
      assert Classifier.status(%{}, %{"status" => "Accepted"}) == :accepted
    end

    test "resolves status from YAML frontmatter" do
      assert Classifier.status(%{"status" => "proposed"}, %{}) == :proposed
    end

    test "unfilled ADR template placeholder resolves to :unknown, not a guessed status" do
      assert Classifier.status(%{}, %{"status" => "[Proposed | Accepted | Deprecated | Superseded]"}) ==
               :unknown
    end

    test "missing status resolves to :unknown, never defaults to :active" do
      assert Classifier.status(%{}, %{}) == :unknown
    end
  end
end
