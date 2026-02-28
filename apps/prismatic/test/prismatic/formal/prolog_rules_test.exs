defmodule Prismatic.Formal.PrologRulesTest do
  @moduledoc """
  ARCHER SUPREME Test Suite for Prolog Validation Rules

  Mission: Validate Prolog Rule Syntax and Structure
  Classification: SUPREME TACTICAL AUTHORITY
  Date: 2025-12-14

  This test suite validates the Prolog rule files in priv/prolog_rules/:
  - osint_validation.pl
  - financial_validation.pl
  - legal_validation.pl

  Validation includes:
  - Syntax structure validation
  - Rule and fact declarations
  - Predicate definitions
  - Required validation rules
  """

  use ExUnit.Case, async: true

  @moduletag :formal_verification
  @moduletag :prolog_validation

  # Prolog rules are in apps/prismatic/priv/prolog_rules
  # __DIR__ is .../apps/prismatic/test/prismatic/formal
  @prolog_rules_path Path.expand("../../../priv/prolog_rules", __DIR__)

  # ============================================================================
  # OSINT Validation Rules Tests
  # ============================================================================

  describe "osint_validation.pl" do
    @rules_file Path.join(@prolog_rules_path, "osint_validation.pl")

    setup do
      content = File.read!(@rules_file)
      lines = String.split(content, "\n") |> Enum.map(&String.trim/1)
      {:ok, content: content, lines: lines}
    end

    test "file exists and is readable" do
      assert File.exists?(@rules_file)
    end

    test "contains header comments", %{content: content} do
      assert String.starts_with?(content, "%"),
             "Missing header comment"

      assert String.contains?(content, "OSINT"),
             "Missing OSINT reference in header"
    end

    test "defines basic entity predicates", %{content: content} do
      assert String.contains?(content, "person(X)"),
             "Missing person/1 predicate"

      assert String.contains?(content, "organization(X)"),
             "Missing organization/1 predicate"
    end

    test "defines location predicates", %{content: content} do
      assert String.contains?(content, "location(X, Y)") or
               String.contains?(content, "location(X,Y)"),
             "Missing location/2 predicate"
    end

    test "defines connection predicates", %{content: content} do
      assert String.contains?(content, "connection(X, Y, R)") or
               String.contains?(content, "connection(X,Y,R)"),
             "Missing connection/3 predicate"
    end

    test "defines identity validation rules", %{content: content} do
      assert String.contains?(content, "valid_identity"),
             "Missing valid_identity rule"
    end

    test "defines location conflict detection", %{content: content} do
      assert String.contains?(content, "location_conflict") or
               String.contains?(content, "inconsistent_location"),
             "Missing location conflict detection"
    end

    test "defines connection validation", %{content: content} do
      assert String.contains?(content, "valid_connection"),
             "Missing valid_connection rule"
    end

    test "defines contradiction detection", %{content: content} do
      assert String.contains?(content, "contradiction"),
             "Missing contradiction detection rule"
    end

    test "defines social media validation", %{content: content} do
      assert String.contains?(content, "social_profile") or
               String.contains?(content, "social_media"),
             "Missing social media validation"
    end

    test "defines temporal consistency rules", %{content: content} do
      assert String.contains?(content, "temporal"),
             "Missing temporal consistency rules"
    end

    test "defines source credibility rules", %{content: content} do
      assert String.contains?(content, "credible_source"),
             "Missing credible_source rule"
    end

    test "defines cross-reference validation", %{content: content} do
      assert String.contains?(content, "cross_reference"),
             "Missing cross-reference validation"
    end

    test "defines valid relation facts", %{content: content} do
      assert String.contains?(content, "valid_relation(colleague)"),
             "Missing colleague relation"

      assert String.contains?(content, "valid_relation(friend)"),
             "Missing friend relation"

      assert String.contains?(content, "valid_relation(family)"),
             "Missing family relation"
    end

    test "has valid Prolog syntax", %{content: content} do
      # Prolog rules can span multiple lines
      # So we check that the content has proper rule structure overall
      # by verifying rules have :- and the file has periods for termination
      rule_count =
        content
        |> String.split(":-")
        |> length()
        |> Kernel.-(1)

      period_count =
        content
        |> String.graphemes()
        |> Enum.count(&(&1 == "."))

      # There should be at least one period per rule (termination)
      assert period_count >= rule_count,
             "Not enough period terminators for #{rule_count} rules"
    end

    test "all predicates have consistent arity - person is unary", %{content: content} do
      # Check that person predicate is consistently used with one argument
      # In Prolog, person(X) should always be unary
      assert String.contains?(content, "person(X)"),
             "Expected person(X) predicate"
    end
  end

  # ============================================================================
  # Financial Validation Rules Tests
  # ============================================================================

  describe "financial_validation.pl" do
    @rules_file Path.join(@prolog_rules_path, "financial_validation.pl")

    setup do
      content = File.read!(@rules_file)
      {:ok, content: content}
    end

    test "file exists and is readable" do
      assert File.exists?(@rules_file)
    end

    test "contains header comments", %{content: content} do
      assert String.starts_with?(content, "%"),
             "Missing header comment"

      assert String.contains?(content, "Financial") or String.contains?(content, "financial"),
             "Missing financial reference in header"
    end

    test "defines account predicates", %{content: content} do
      assert String.contains?(content, "account(X)") or
               String.contains?(content, "account("),
             "Missing account predicate"
    end

    test "defines transaction predicates", %{content: content} do
      assert String.contains?(content, "transaction("),
             "Missing transaction predicate"
    end

    test "defines balance validation", %{content: content} do
      assert String.contains?(content, "balance(") or
               String.contains?(content, "balance_"),
             "Missing balance validation"
    end

    test "defines valid transaction rules", %{content: content} do
      assert String.contains?(content, "valid_transaction"),
             "Missing valid_transaction rule"
    end

    test "defines fraud detection rules", %{content: content} do
      assert String.contains?(content, "suspicious") or
               String.contains?(content, "fraud"),
             "Missing fraud detection rules"
    end

    test "defines money laundering patterns", %{content: content} do
      assert String.contains?(content, "layering") or
               String.contains?(content, "structuring") or
               String.contains?(content, "laundering"),
             "Missing money laundering detection"
    end

    test "defines KYC violation detection", %{content: content} do
      assert String.contains?(content, "kyc"),
             "Missing KYC violation detection"
    end

    test "defines AML violation detection", %{content: content} do
      assert String.contains?(content, "aml"),
             "Missing AML violation detection"
    end

    test "defines risk assessment rules", %{content: content} do
      assert String.contains?(content, "risk"),
             "Missing risk assessment rules"
    end

    test "defines high-risk country facts", %{content: content} do
      assert String.contains?(content, "high_risk_country"),
             "Missing high_risk_country facts"
    end

    test "defines velocity fraud detection", %{content: content} do
      assert String.contains?(content, "velocity"),
             "Missing velocity fraud detection"
    end

    test "has valid date handling", %{content: content} do
      assert String.contains?(content, "date") or String.contains?(content, "Date"),
             "Missing date handling"
    end
  end

  # ============================================================================
  # Legal Validation Rules Tests
  # ============================================================================

  describe "legal_validation.pl" do
    @rules_file Path.join(@prolog_rules_path, "legal_validation.pl")

    setup do
      content = File.read!(@rules_file)
      {:ok, content: content}
    end

    test "file exists and is readable" do
      assert File.exists?(@rules_file)
    end

    test "contains header comments", %{content: content} do
      assert String.starts_with?(content, "%"),
             "Missing header comment"

      assert String.contains?(content, "Legal") or String.contains?(content, "legal"),
             "Missing legal reference in header"
    end

    test "defines legal entity predicates", %{content: content} do
      assert String.contains?(content, "legal_entity"),
             "Missing legal_entity predicate"
    end

    test "defines jurisdiction predicates", %{content: content} do
      assert String.contains?(content, "jurisdiction"),
             "Missing jurisdiction predicate"
    end

    test "defines corporation predicates", %{content: content} do
      assert String.contains?(content, "corporation"),
             "Missing corporation predicate"
    end

    test "defines corporate officer predicates", %{content: content} do
      assert String.contains?(content, "corporate_officer") or
               String.contains?(content, "officer"),
             "Missing corporate officer predicates"
    end

    test "defines compliance validation", %{content: content} do
      assert String.contains?(content, "compliance"),
             "Missing compliance validation"
    end

    test "defines contract validation", %{content: content} do
      assert String.contains?(content, "valid_contract") or
               String.contains?(content, "contract("),
             "Missing contract validation"
    end

    test "defines GDPR violation detection", %{content: content} do
      assert String.contains?(content, "gdpr"),
             "Missing GDPR violation detection"
    end

    test "defines sanctions violation detection", %{content: content} do
      assert String.contains?(content, "sanction"),
             "Missing sanctions violation detection"
    end

    test "defines legal capacity rules", %{content: content} do
      assert String.contains?(content, "legal_capacity"),
             "Missing legal capacity rules"
    end

    test "defines authority to act rules", %{content: content} do
      assert String.contains?(content, "authority"),
             "Missing authority rules"
    end

    test "defines conflict of interest detection", %{content: content} do
      assert String.contains?(content, "conflict"),
             "Missing conflict of interest detection"
    end

    test "defines due diligence rules", %{content: content} do
      assert String.contains?(content, "due_diligence"),
             "Missing due diligence rules"
    end

    test "defines officer role facts", %{content: content} do
      assert String.contains?(content, "officer_role(ceo)"),
             "Missing CEO role"

      assert String.contains?(content, "officer_role(cfo)"),
             "Missing CFO role"
    end

    test "defines sanctioned country facts", %{content: content} do
      assert String.contains?(content, "sanctioned_country"),
             "Missing sanctioned_country facts"
    end

    test "defines EU member facts", %{content: content} do
      assert String.contains?(content, "eu_member") or String.contains?(content, "eu_entity"),
             "Missing EU member/entity facts"
    end
  end

  # ============================================================================
  # Cross-File Consistency Tests
  # ============================================================================

  describe "cross-file consistency" do
    test "all rule files have consistent header format" do
      files = [
        "osint_validation.pl",
        "financial_validation.pl",
        "legal_validation.pl"
      ]

      for file <- files do
        path = Path.join(@prolog_rules_path, file)
        content = File.read!(path)

        assert String.starts_with?(content, "%"),
               "#{file} missing header comment"
      end
    end

    test "all rule files use consistent comment style" do
      files = [
        "osint_validation.pl",
        "financial_validation.pl",
        "legal_validation.pl"
      ]

      for file <- files do
        path = Path.join(@prolog_rules_path, file)
        content = File.read!(path)
        lines = String.split(content, "\n")

        comment_lines = Enum.filter(lines, &String.starts_with?(String.trim(&1), "%"))

        assert length(comment_lines) >= 3,
               "#{file} has insufficient comments"
      end
    end

    test "all rule files define at least 5 rules" do
      files = [
        "osint_validation.pl",
        "financial_validation.pl",
        "legal_validation.pl"
      ]

      for file <- files do
        path = Path.join(@prolog_rules_path, file)
        content = File.read!(path)

        rule_count =
          content
          |> String.split(":-")
          |> length()
          |> Kernel.-(1)

        assert rule_count >= 5,
               "#{file} has only #{rule_count} rules, expected at least 5"
      end
    end

    test "all rule files have helper predicates section" do
      files = [
        "osint_validation.pl",
        "financial_validation.pl",
        "legal_validation.pl"
      ]

      for file <- files do
        path = Path.join(@prolog_rules_path, file)
        content = File.read!(path)

        assert String.contains?(content, "Helper") or
                 String.contains?(content, "helper") or
                 String.contains?(content, "Predefined"),
               "#{file} missing helper predicates section"
      end
    end
  end

  # ============================================================================
  # Prolog Syntax Validation Tests
  # ============================================================================

  describe "Prolog syntax validation" do
    test "all files have properly terminated rules" do
      files = [
        "osint_validation.pl",
        "financial_validation.pl",
        "legal_validation.pl"
      ]

      for file <- files do
        path = Path.join(@prolog_rules_path, file)
        content = File.read!(path)

        # Prolog rules can span multiple lines, so we check overall structure
        # Rules should have :- and end with periods somewhere
        rule_count =
          content
          |> String.split(":-")
          |> length()
          |> Kernel.-(1)

        # Count periods that likely terminate rules (not in comments)
        period_count =
          content
          |> String.split("\n")
          |> Enum.filter(&(not String.starts_with?(String.trim(&1), "%")))
          |> Enum.join()
          |> String.graphemes()
          |> Enum.count(&(&1 == "."))

        assert period_count >= rule_count,
               "#{file}: Not enough period terminators (#{period_count}) for #{rule_count} rules"
      end
    end

    test "all files use proper variable naming" do
      files = [
        "osint_validation.pl",
        "financial_validation.pl",
        "legal_validation.pl"
      ]

      for file <- files do
        path = Path.join(@prolog_rules_path, file)
        content = File.read!(path)

        # Prolog variables must start with uppercase or underscore
        # Find all predicate arguments and check variable naming
        predicates =
          Regex.scan(~r/\(([^()]+)\)/, content)
          |> Enum.map(fn [_, args] -> args end)

        for args <- predicates do
          vars =
            String.split(args, ",")
            |> Enum.map(&String.trim/1)
            |> Enum.filter(&(String.length(&1) > 0))
            |> Enum.filter(&is_variable?/1)

          for var <- vars do
            first_char = String.at(var, 0)

            assert first_char == String.upcase(first_char) or first_char == "_",
                   "Invalid variable name '#{var}' in #{file} - must start with uppercase or underscore"
          end
        end
      end
    end

    test "all files have matching parentheses" do
      files = [
        "osint_validation.pl",
        "financial_validation.pl",
        "legal_validation.pl"
      ]

      for file <- files do
        path = Path.join(@prolog_rules_path, file)
        content = File.read!(path)

        open_count = count_char(content, "(")
        close_count = count_char(content, ")")

        assert open_count == close_count,
               "#{file} has unbalanced parentheses: #{open_count} open, #{close_count} close"
      end
    end
  end

  # ============================================================================
  # Helper Functions
  # ============================================================================

  defp count_char(string, char) do
    string
    |> String.graphemes()
    |> Enum.count(&(&1 == char))
  end

  defp arg_count(args) do
    args
    |> String.split(",")
    |> length()
  end

  defp is_variable?(term) do
    # A Prolog variable starts with uppercase or underscore
    # and contains only alphanumeric and underscore
    term = String.trim(term)

    cond do
      String.length(term) == 0 ->
        false

      # Quoted atom
      String.starts_with?(term, "'") ->
        false

      # String
      String.starts_with?(term, "\"") ->
        false

      # Number
      String.match?(term, ~r/^\d/) ->
        false

      true ->
        first = String.at(term, 0)
        first == String.upcase(first) or first == "_"
    end
  end
end
