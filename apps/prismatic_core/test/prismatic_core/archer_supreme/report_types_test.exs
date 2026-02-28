defmodule PrismaticCore.ArcherSupreme.ReportTypesTest do
  use ExUnit.Case, async: true

  alias PrismaticCore.ArcherSupreme.ReportTypes

  describe "build/2 for :strategic" do
    test "accepts valid map" do
      params = %{title: "T1", summary: "S1", actions: ["A1", "A2"]}
      assert {:ok, report} = ReportTypes.build(:strategic, params)
      assert report.title == "T1"
      assert report.summary == "S1"
      assert report.actions == ["A1", "A2"]
    end

    test "accepts valid string-key map" do
      params = %{"title" => "T2", "summary" => "S2", "actions" => ["A"]}
      assert {:ok, report} = ReportTypes.build(:strategic, params)
      assert report.title == "T2"
      assert report.summary == "S2"
      assert report.actions == ["A"]
    end

    test "rejects missing fields" do
      assert {:error, :invalid_strategic_report} = ReportTypes.build(:strategic, %{})
    end

    test "rejects non-list actions" do
      assert {:error, :invalid_strategic_report} = ReportTypes.build(:strategic, %{title: "T", summary: "S", actions: "notalist"})
    end

    test "rejects non-binary actions" do
      assert {:error, :invalid_strategic_report} = ReportTypes.build(:strategic, %{title: "T", summary: "S", actions: ["ok", 123]})
    end
  end

  describe "build/2 for :operational" do
    test "accepts valid map" do
      params = %{title: "O1", incidents: ["I1", "I2"], status: "Stable"}
      assert {:ok, report} = ReportTypes.build(:operational, params)
      assert report.title == "O1"
      assert report.incidents == ["I1", "I2"]
      assert report.status == "Stable"
    end

    test "accepts valid string-key map" do
      params = %{"title" => "O2", "incidents" => ["I"], "status" => "Down"}
      assert {:ok, report} = ReportTypes.build(:operational, params)
      assert report.title == "O2"
      assert report.incidents == ["I"]
      assert report.status == "Down"
    end

    test "rejects missing fields" do
      assert {:error, :invalid_operational_report} = ReportTypes.build(:operational, %{})
    end

    test "rejects non-list incidents" do
      assert {:error, :invalid_operational_report} = ReportTypes.build(:operational, %{title: "T", incidents: "notalist", status: "S"})
    end

    test "rejects non-binary incidents" do
      assert {:error, :invalid_operational_report} = ReportTypes.build(:operational, %{title: "T", incidents: ["ok", 123], status: "S"})
    end
  end

  describe "build/2 for :health_compliance" do
    test "accepts valid map" do
      params = %{title: "H1", compliance: "Full", notes: ["N1", "N2"]}
      assert {:ok, report} = ReportTypes.build(:health_compliance, params)
      assert report.title == "H1"
      assert report.compliance == "Full"
      assert report.notes == ["N1", "N2"]
    end

    test "accepts valid string-key map" do
      params = %{"title" => "H2", "compliance" => "Partial", "notes" => ["N"]}
      assert {:ok, report} = ReportTypes.build(:health_compliance, params)
      assert report.title == "H2"
      assert report.compliance == "Partial"
      assert report.notes == ["N"]
    end

    test "rejects missing fields" do
      assert {:error, :invalid_health_compliance_report} = ReportTypes.build(:health_compliance, %{})
    end

    test "rejects non-list notes" do
      assert {:error, :invalid_health_compliance_report} = ReportTypes.build(:health_compliance, %{title: "T", compliance: "C", notes: "notalist"})
    end

    test "rejects non-binary notes" do
      assert {:error, :invalid_health_compliance_report} = ReportTypes.build(:health_compliance, %{title: "T", compliance: "C", notes: ["ok", 123]})
    end
  end
end
