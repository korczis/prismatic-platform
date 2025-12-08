defmodule Credo.Check.Prismatic.OSINTConfidenceScoreTest do
  use Credo.Test.Case

  alias Credo.Check.Prismatic.OSINTConfidenceScore

  @moduletag :prismatic_checks

  describe "OSINT confidence score enforcement" do
    test "reports issue for OSINT data without confidence" do
      source = """
      defmodule Prismatic.OSINT.TestFinding do
        def create_finding(data) do
          %{
            title: data.title,
            source: data.source,
            source_ref: data.url,
            risk_level: :high
          }
        end
      end
      """

      issues = execute_check(source, OSINTConfidenceScore)
      assert length(issues) == 1
      assert hd(issues).message =~ "confidence score"
    end

    test "accepts OSINT data with confidence score" do
      source = """
      defmodule Prismatic.OSINT.TestFinding do
        def create_finding(data) do
          %{
            title: data.title,
            source: data.source,
            source_ref: data.url,
            risk_level: :high,
            confidence: 0.85
          }
        end
      end
      """

      issues = execute_check(source, OSINTConfidenceScore)
      assert issues == []
    end

    test "accepts OSINT data with confidence_score key" do
      source = """
      defmodule Prismatic.OSINT.Intelligence do
        def create_result(data) do
          %{
            title: data.title,
            source: data.source,
            risk_level: :medium,
            confidence_score: 0.92
          }
        end
      end
      """

      issues = execute_check(source, OSINTConfidenceScore)
      assert issues == []
    end

    test "ignores non-OSINT modules" do
      source = """
      defmodule MyApp.Users do
        def create_user(data) do
          %{
            name: data.name,
            email: data.email
          }
        end
      end
      """

      issues = execute_check(source, OSINTConfidenceScore)
      assert issues == []
    end

    test "ignores excluded functions like to_map" do
      source = """
      defmodule Prismatic.OSINT.Finding do
        def to_map(finding) do
          %{
            title: finding.title,
            source: finding.source,
            risk_level: finding.risk_level
          }
        end
      end
      """

      issues = execute_check(source, OSINTConfidenceScore)
      assert issues == []
    end

    test "ignores maps without OSINT indicators" do
      source = """
      defmodule Prismatic.OSINT.Utils do
        def config do
          %{
            timeout: 5000,
            retries: 3
          }
        end
      end
      """

      issues = execute_check(source, OSINTConfidenceScore)
      assert issues == []
    end
  end

  defp execute_check(source, check, params \\ []) do
    source
    |> to_source_file("apps/prismatic/lib/prismatic/osint/test_finding.ex")
    |> check.run(params)
  end
end
