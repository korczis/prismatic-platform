defmodule PrismaticCrisisIntelligence.ScenarioMatcherTest do
  use ExUnit.Case, async: true

  alias PrismaticCrisisIntelligence.ScenarioMatcher

  defp unique_name do
    :"test_scenario_matcher_#{System.unique_integer([:positive])}"
  end

  defp start_matcher(opts \\ []) do
    name = Keyword.get_lazy(opts, :name, &unique_name/0)
    {:ok, pid} = ScenarioMatcher.start_link(name: name)
    {pid, name}
  end

  describe "start_link/1" do
    test "starts with default options and returns pid" do
      name = unique_name()
      assert {:ok, pid} = ScenarioMatcher.start_link(name: name)
      assert is_pid(pid)
      assert Process.alive?(pid)
    end

    test "starts with custom name and is addressable by that name" do
      name = unique_name()
      {:ok, pid} = ScenarioMatcher.start_link(name: name)
      assert Process.whereis(name) == pid
    end

    test "returns error when starting with an already-used name" do
      name = unique_name()
      {:ok, _pid} = ScenarioMatcher.start_link(name: name)
      assert {:error, {:already_started, _}} = ScenarioMatcher.start_link(name: name)
    end
  end

  describe "get_templates/1" do
    test "returns 7 default templates on startup" do
      {_pid, name} = start_matcher()
      assert {:ok, templates} = ScenarioMatcher.get_templates(name)
      assert length(templates) == 7
    end

    test "each template has required fields" do
      {_pid, name} = start_matcher()
      {:ok, templates} = ScenarioMatcher.get_templates(name)

      for template <- templates do
        assert is_binary(template.id)
        assert is_binary(template.name)
        assert is_atom(template.type)
        assert %MapSet{} = template.indicators
        assert is_atom(template.severity)
        assert is_binary(template.response_protocol)
      end
    end

    test "template IDs include all expected scenarios" do
      {_pid, name} = start_matcher()
      {:ok, templates} = ScenarioMatcher.get_templates(name)
      ids = Enum.map(templates, & &1.id) |> Enum.sort()

      assert ids == [
               "cyber-ransomware",
               "data-breach",
               "ddos-attack",
               "financial-fraud",
               "insider-threat",
               "reputational",
               "supply-chain"
             ]
    end
  end

  describe "match_indicators/2 - ransomware template" do
    test "matches all 4 ransomware indicators with score 1.0" do
      {_pid, name} = start_matcher()

      indicators = ["file_encryption", "ransom_note", "lateral_movement", "c2_communication"]
      {:ok, matches} = ScenarioMatcher.match_indicators(name, indicators)

      ransomware = Enum.find(matches, &(&1.scenario_id == "cyber-ransomware"))
      assert ransomware != nil
      assert ransomware.match_score == 1.0
      assert length(ransomware.matched_indicators) == 4
    end

    test "matches 2 of 4 ransomware indicators with score 0.5" do
      {_pid, name} = start_matcher()

      indicators = ["file_encryption", "ransom_note"]
      {:ok, matches} = ScenarioMatcher.match_indicators(name, indicators)

      ransomware = Enum.find(matches, &(&1.scenario_id == "cyber-ransomware"))
      assert ransomware != nil
      assert ransomware.match_score == 0.5
      assert length(ransomware.matched_indicators) == 2
    end

    test "matches 1 of 4 ransomware indicators with score 0.25" do
      {_pid, name} = start_matcher()

      indicators = ["file_encryption"]
      {:ok, matches} = ScenarioMatcher.match_indicators(name, indicators)

      ransomware = Enum.find(matches, &(&1.scenario_id == "cyber-ransomware"))
      assert ransomware != nil
      assert ransomware.match_score == 0.25
    end
  end

  describe "match_indicators/2 - data breach template" do
    test "matches all 4 data breach indicators with score 1.0" do
      {_pid, name} = start_matcher()

      indicators = ["data_exfiltration", "unusual_access", "credential_theft", "database_dump"]
      {:ok, matches} = ScenarioMatcher.match_indicators(name, indicators)

      breach = Enum.find(matches, &(&1.scenario_id == "data-breach"))
      assert breach != nil
      assert breach.match_score == 1.0
      assert length(breach.matched_indicators) == 4
    end

    test "matches partial data breach indicators" do
      {_pid, name} = start_matcher()

      indicators = ["data_exfiltration", "credential_theft"]
      {:ok, matches} = ScenarioMatcher.match_indicators(name, indicators)

      breach = Enum.find(matches, &(&1.scenario_id == "data-breach"))
      assert breach != nil
      assert breach.match_score == 0.5
    end
  end

  describe "match_indicators/2 - no matches" do
    test "returns empty list for completely unknown indicators" do
      {_pid, name} = start_matcher()

      indicators = ["unknown_indicator_1", "unknown_indicator_2", "totally_random"]
      {:ok, matches} = ScenarioMatcher.match_indicators(name, indicators)

      assert matches == []
    end

    test "returns empty list for empty indicators" do
      {_pid, name} = start_matcher()
      {:ok, matches} = ScenarioMatcher.match_indicators(name, [])
      assert matches == []
    end
  end

  describe "match_indicators/2 - partial matches with correct scoring" do
    test "cross-template indicator matches multiple templates" do
      {_pid, name} = start_matcher()

      # "lateral_movement" is only in ransomware, "privilege_escalation" only in insider-threat
      indicators = ["lateral_movement", "privilege_escalation"]
      {:ok, matches} = ScenarioMatcher.match_indicators(name, indicators)

      assert length(matches) == 2

      ransomware = Enum.find(matches, &(&1.scenario_id == "cyber-ransomware"))
      insider = Enum.find(matches, &(&1.scenario_id == "insider-threat"))

      assert ransomware.match_score == 0.25
      assert insider.match_score == 0.25
    end

    test "score is |intersection| / |template.indicators|" do
      {_pid, name} = start_matcher()

      # supply-chain has 3 indicators, match 2 of them
      indicators = ["dependency_compromise", "build_tampering"]
      {:ok, matches} = ScenarioMatcher.match_indicators(name, indicators)

      supply_chain = Enum.find(matches, &(&1.scenario_id == "supply-chain"))
      assert supply_chain != nil
      # 2/3 rounded to 3 decimals
      assert supply_chain.match_score == Float.round(2 / 3, 3)
    end
  end

  describe "match_indicators/2 - sorting" do
    test "results are sorted by score descending" do
      {_pid, name} = start_matcher()

      # Match ransomware fully (1.0) and insider-threat partially (0.25)
      indicators = [
        "file_encryption",
        "ransom_note",
        "lateral_movement",
        "c2_communication",
        "privilege_escalation"
      ]

      {:ok, matches} = ScenarioMatcher.match_indicators(name, indicators)

      scores = Enum.map(matches, & &1.match_score)
      assert scores == Enum.sort(scores, :desc)
      assert hd(scores) == 1.0
    end
  end

  describe "match_indicators/2 - matched_at timestamp" do
    test "each match result includes a matched_at DateTime" do
      {_pid, name} = start_matcher()

      {:ok, matches} = ScenarioMatcher.match_indicators(name, ["file_encryption"])

      for match <- matches do
        assert %DateTime{} = match.matched_at
      end
    end
  end

  describe "match history tracking" do
    test "history accumulates across sequential matches" do
      {_pid, name} = start_matcher()

      ScenarioMatcher.match_indicators(name, ["file_encryption"])
      ScenarioMatcher.match_indicators(name, ["data_exfiltration"])
      ScenarioMatcher.match_indicators(name, ["traffic_spike"])

      {:ok, status} = ScenarioMatcher.get_status(name)
      # Each match produces 1 result, so 3 total
      assert status.total_matches == 3
    end

    test "history is capped at 1000 entries" do
      {_pid, name} = start_matcher()

      # Each call with "file_encryption" produces 1 match result.
      # To exceed 1000 we need > 1000 calls with single-match indicators.
      # Use indicators that match multiple templates to fill faster.
      # ransomware(4) + data-breach(4) overlap on none, so mix indicators from multiple templates.
      # "file_encryption" matches ransomware only = 1 per call.
      # We need 1001 calls.
      # For efficiency, match indicators hitting multiple templates.
      # All 4 ransomware + all 4 data-breach + all 3 supply-chain + ... = many matches per call.
      all_indicators = [
        "file_encryption",
        "ransom_note",
        "lateral_movement",
        "c2_communication",
        "data_exfiltration",
        "unusual_access",
        "credential_theft",
        "database_dump",
        "dependency_compromise",
        "build_tampering",
        "signature_mismatch",
        "privilege_escalation",
        "unusual_hours",
        "bulk_download",
        "policy_violation",
        "transaction_anomaly",
        "account_takeover",
        "wire_fraud",
        "invoice_manipulation",
        "traffic_spike",
        "service_degradation",
        "botnet_activity",
        "negative_media",
        "social_media_spike",
        "customer_complaints",
        "regulatory_inquiry"
      ]

      # Each call matches all 7 templates = 7 entries per call
      # 1000 / 7 = ~143 calls to fill, need 144 to exceed
      for _ <- 1..144 do
        ScenarioMatcher.match_indicators(name, all_indicators)
      end

      {:ok, status} = ScenarioMatcher.get_status(name)
      assert status.total_matches == 1000
    end
  end

  describe "get_status/1" do
    test "returns status map with required keys on fresh start" do
      {_pid, name} = start_matcher()
      {:ok, status} = ScenarioMatcher.get_status(name)

      assert Map.has_key?(status, :template_count)
      assert Map.has_key?(status, :total_matches)
      assert Map.has_key?(status, :uptime_seconds)
    end

    test "template_count is 7 on fresh start" do
      {_pid, name} = start_matcher()
      {:ok, status} = ScenarioMatcher.get_status(name)
      assert status.template_count == 7
    end

    test "total_matches is 0 on fresh start" do
      {_pid, name} = start_matcher()
      {:ok, status} = ScenarioMatcher.get_status(name)
      assert status.total_matches == 0
    end

    test "uptime_seconds is non-negative" do
      {_pid, name} = start_matcher()
      {:ok, status} = ScenarioMatcher.get_status(name)
      assert status.uptime_seconds >= 0
    end

    test "total_matches increments after a match call" do
      {_pid, name} = start_matcher()
      ScenarioMatcher.match_indicators(name, ["file_encryption", "ransom_note"])
      {:ok, status} = ScenarioMatcher.get_status(name)
      # "file_encryption" + "ransom_note" matches ransomware only = 1 match
      assert status.total_matches == 1
    end
  end

  describe "edge cases" do
    test "duplicate indicators do not inflate score" do
      {_pid, name} = start_matcher()

      indicators = ["file_encryption", "file_encryption", "file_encryption"]
      {:ok, matches} = ScenarioMatcher.match_indicators(name, indicators)

      ransomware = Enum.find(matches, &(&1.scenario_id == "cyber-ransomware"))
      assert ransomware != nil
      # MapSet deduplicates, so only 1 unique indicator matched out of 4
      assert ransomware.match_score == 0.25
    end

    test "very large indicator list works correctly" do
      {_pid, name} = start_matcher()

      # Generate a large list with some real indicators mixed in
      fake_indicators = Enum.map(1..1000, &"fake_indicator_#{&1}")
      real_indicators = ["file_encryption", "data_exfiltration"]
      indicators = fake_indicators ++ real_indicators

      {:ok, matches} = ScenarioMatcher.match_indicators(name, indicators)

      ransomware = Enum.find(matches, &(&1.scenario_id == "cyber-ransomware"))
      breach = Enum.find(matches, &(&1.scenario_id == "data-breach"))

      assert ransomware.match_score == 0.25
      assert breach.match_score == 0.25
    end

    test "matched_indicators list contains only the intersected indicators" do
      {_pid, name} = start_matcher()

      indicators = ["file_encryption", "ransom_note", "totally_unrelated"]
      {:ok, matches} = ScenarioMatcher.match_indicators(name, indicators)

      ransomware = Enum.find(matches, &(&1.scenario_id == "cyber-ransomware"))
      matched = MapSet.new(ransomware.matched_indicators)
      assert MapSet.equal?(matched, MapSet.new(["file_encryption", "ransom_note"]))
    end
  end
end
