defmodule Prismatic.Orchestration.Commands.OSINTCzechICOTest do
  use Prismatic.DataCase, async: true

  alias Prismatic.Orchestration.Commands.OSINTCzechICO
  alias Prismatic.Investigations

  describe "execute/1" do
    test "executes complete OSINT IČO investigation workflow" do
      params = %{
        ico: "12345678",
        depth: 2,
        priority: :high
      }

      assert {:ok, result} = OSINTCzechICO.execute(params)
      assert result.job_id
      assert result.session_id
      assert result.status == "pending"
      assert result.command == "osint_czech_ico_network"
      assert result.parameters.ico == "12345678"
      assert result.parameters.depth == 2
    end

    test "validates IČO parameter" do
      params = %{
        ico: "12345678",
        depth: 1
      }

      assert {:ok, result} = OSINTCzechICO.execute(params)
      assert result.parameters.ico == "12345678"
    end

    test "returns error for missing IČO" do
      params = %{depth: 1}

      assert {:error, :missing_ico} = OSINTCzechICO.execute(params)
    end

    test "returns error for invalid IČO format" do
      params = %{ico: "invalid", depth: 1}

      assert {:error, :invalid_ico} = OSINTCzechICO.execute(params)
    end

    test "returns error for invalid depth" do
      params = %{ico: "12345678", depth: 10}

      assert {:error, :invalid_depth} = OSINTCzechICO.execute(params)
    end

    test "creates investigation case with correct metadata" do
      params = %{
        ico: "87654321",
        depth: 3,
        priority: :urgent
      }

      assert {:ok, result} = OSINTCzechICO.execute(params)

      case_record = Investigations.get_case!(result.session_id)
      assert case_record.identifier == "87654321"
      assert case_record.identifier_type == :ico
      assert case_record.priority == :urgent
      assert case_record.metadata["command"] == "osint_czech_ico_network"
      assert case_record.metadata["depth"] == 3
      assert "osint" in case_record.tags
      assert "czech-business" in case_record.tags
    end

    test "starts epistemic run with correct status" do
      params = %{ico: "11111111", depth: 1}

      assert {:ok, result} = OSINTCzechICO.execute(params)

      run = Investigations.get_run!(result.job_id)
      assert run.status == :pending
      assert run.case_id == result.session_id
    end

    # Requires RunCoordinator implementation
    @tag :skip
    test "orchestrates agents via RunCoordinator" do
      params = %{ico: "22222222", depth: 2}

      assert {:ok, result} = OSINTCzechICO.execute(params)

      # RunCoordinator should be started and agents selected
      # Full verification requires RunCoordinator implementation
      assert result.job_id
    end
  end

  describe "validate_params/1" do
    test "validates valid IČO" do
      params = %{ico: "12345678", depth: 1}

      assert {:ok, validated} = OSINTCzechICO.validate_params(params)
      assert validated.ico == "12345678"
      assert validated.depth == 1
      assert validated.priority == :normal
    end

    test "sets default depth" do
      params = %{ico: "12345678"}

      assert {:ok, validated} = OSINTCzechICO.validate_params(params)
      assert validated.depth == 1
    end

    test "sets default priority" do
      params = %{ico: "12345678"}

      assert {:ok, validated} = OSINTCzechICO.validate_params(params)
      assert validated.priority == :normal
    end

    test "accepts custom priority" do
      params = %{ico: "12345678", priority: :high}

      assert {:ok, validated} = OSINTCzechICO.validate_params(params)
      assert validated.priority == :high
    end

    test "validates depth range (1-5)" do
      for depth <- 1..5 do
        params = %{ico: "12345678", depth: depth}
        assert {:ok, validated} = OSINTCzechICO.validate_params(params)
        assert validated.depth == depth
      end

      assert {:error, :invalid_depth} =
               OSINTCzechICO.validate_params(%{ico: "12345678", depth: 0})

      assert {:error, :invalid_depth} =
               OSINTCzechICO.validate_params(%{ico: "12345678", depth: 6})
    end

    test "accepts IČO as integer" do
      params = %{ico: 12_345_678}

      assert {:ok, validated} = OSINTCzechICO.validate_params(params)
      assert validated.ico == "12345678"
    end

    test "trims whitespace from IČO" do
      params = %{ico: "  12345678  "}

      assert {:ok, validated} = OSINTCzechICO.validate_params(params)
      assert validated.ico == "12345678"
    end
  end

  describe "E2E integration test" do
    # Full E2E test requires complete RunCoordinator + Agent implementation
    @tag :skip
    test "complete OSINT workflow from API to report" do
      # 1. Create session via command
      params = %{ico: "12345678", depth: 2}
      assert {:ok, result} = OSINTCzechICO.execute(params)

      # 2. Poll status until complete
      # (Would use Process.sleep in real test, but async here)

      # 3. Verify artifacts collected
      {:ok, artifacts} = Investigations.list_ir_results(result.job_id)
      assert length(artifacts) > 0

      # 4. Verify final report generated
      assert {:ok, report} = Investigations.get_report_for_run(result.job_id)
      assert report.summary
      assert report.confidence_score > 0.0
    end
  end
end
