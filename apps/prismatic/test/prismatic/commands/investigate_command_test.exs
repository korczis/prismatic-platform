defmodule Prismatic.Commands.InvestigateCommandTest do
  use ExUnit.Case, async: true
  doctest Prismatic.Commands.InvestigateCommand

  alias Prismatic.Commands.InvestigateCommand

  @moduletag :dd_mvp

  describe "execute/2" do
    test "starts investigation with string subject" do
      subject = "Test Company Ltd"

      assert {:ok, response} = InvestigateCommand.execute(subject)
      assert is_binary(response)
      assert response =~ "Investigation started"
      assert response =~ "Test Company Ltd"
      assert response =~ "/dd/"
    end

    test "starts investigation with map subject" do
      subject = %{name: "Test Company", ico: "12345", country: "CZ"}

      assert {:ok, response} = InvestigateCommand.execute(subject)
      assert response =~ "Test Company"
    end

    test "returns JSON response when format: :json" do
      subject = "Test Company"

      assert {:ok, response} = InvestigateCommand.execute(subject, format: :json)
      assert is_map(response)
      assert Map.has_key?(response, :investigation_id)
      assert Map.has_key?(response, :url)
      assert Map.has_key?(response, :status)
      assert response.status == "running"
      assert response.providers == ["stub_basic_profile"]
      assert response.eta_seconds == 60
    end

    test "includes shortened investigation ID in text response" do
      {:ok, response} = InvestigateCommand.execute("Test")

      # Extract investigation ID from response
      [short_id] = Regex.run(~r/#([a-f0-9]{8})/, response, capture: :all_but_first)

      assert String.length(short_id) == 8
    end
  end

  describe "parse_args/1" do
    test "parses plain string subject" do
      assert {:ok, "REDACTED s.r.o."} = InvestigateCommand.parse_args("/investigate REDACTED s.r.o.")
    end

    test "parses ico:value format" do
      assert {:ok, %{ico: "24138819"}} =
               InvestigateCommand.parse_args("/investigate ico:24138819")
    end

    test "parses name:value format" do
      assert {:ok, %{name: "REDACTED"}} = InvestigateCommand.parse_args("/investigate name:REDACTED")
    end

    test "parses JSON object" do
      json = ~s({"name": "REDACTED s.r.o.", "ico": "24138819"})

      assert {:ok, %{"name" => "REDACTED s.r.o.", "ico" => "24138819"}} =
               InvestigateCommand.parse_args("/investigate #{json}")
    end

    test "handles case-insensitive /investigate prefix" do
      assert {:ok, "Test"} = InvestigateCommand.parse_args("/INVESTIGATE Test")
      assert {:ok, "Test"} = InvestigateCommand.parse_args("/Investigate Test")
    end

    test "trims whitespace" do
      assert {:ok, "Test"} = InvestigateCommand.parse_args("/investigate    Test   ")
    end

    test "returns error for empty args" do
      assert {:error, :invalid_args} = InvestigateCommand.parse_args("/investigate")
      assert {:error, :invalid_args} = InvestigateCommand.parse_args("/investigate   ")
    end

    test "returns error for invalid JSON" do
      assert {:error, :invalid_args} =
               InvestigateCommand.parse_args("/investigate {invalid json}")
    end

    test "returns error for invalid key-value format" do
      assert {:error, :invalid_args} =
               InvestigateCommand.parse_args("/investigate invalid:format:extra")
    end

    test "only accepts known keys in key-value format" do
      assert {:ok, %{ico: "123"}} = InvestigateCommand.parse_args("/investigate ico:123")
      assert {:ok, %{name: "Test"}} = InvestigateCommand.parse_args("/investigate name:Test")
      assert {:ok, %{country: "CZ"}} = InvestigateCommand.parse_args("/investigate country:CZ")

      # Unknown key defaults to plain string
      assert {:error, :invalid_args} = InvestigateCommand.parse_args("/investigate unknown:value")
    end
  end

  describe "help/0" do
    test "returns help text" do
      help = InvestigateCommand.help()

      assert is_binary(help)
      assert help =~ "/investigate"
      assert help =~ "Usage:"
      assert help =~ "Examples:"
      assert help =~ "ico:"
      assert help =~ "Response:"
    end
  end

  describe "integration with DueDiligenceSociety" do
    test "investigation can be retrieved after starting" do
      subject = "Integration Test Company"

      # Start investigation
      {:ok, response} = InvestigateCommand.execute(subject, format: :json)
      investigation_id = response.investigation_id

      # Wait a bit for async providers to complete
      Process.sleep(100)

      # Verify investigation exists
      assert {:ok, _summary} =
               Prismatic.Agents.Societies.DueDiligenceSociety.get_status(investigation_id)
    end

    test "multiple investigations can run concurrently" do
      subjects = ["Company A", "Company B", "Company C"]

      # Start multiple investigations
      results =
        subjects
        |> Enum.map(fn subject ->
          {:ok, response} = InvestigateCommand.execute(subject, format: :json)
          response.investigation_id
        end)

      # All should have unique IDs
      assert length(results) == length(Enum.uniq(results))

      # All should be retrievable
      for id <- results do
        Process.sleep(50)
        assert {:ok, _} = Prismatic.Agents.Societies.DueDiligenceSociety.get_status(id)
      end
    end
  end

  describe "error handling" do
    test "returns error tuple on invalid subject" do
      # DueDiligenceSociety should validate subject
      # This test assumes empty string is invalid
      assert {:error, _reason} = InvestigateCommand.execute("")
    end
  end
end
