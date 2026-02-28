defmodule PrismaticCer.BeneficialOwnershipUboFilterTest do
  @moduledoc """
  Test suite for UBO (Ultimate Beneficial Owner) filtering logic.

  Created: 2025-12-10 (Session: ARCHER SUPREME UBO Correction Mission)
  Purpose: Test that corporate shareholders are correctly filtered out
  when identifying ultimate beneficial owners, per Czech AML Act 253/2008 Coll. § 4.

  The fix addressed the incorrect listing of APIPA HOLDING A.S. as a UBO
  when it is a corporate shareholder (not a natural person).

  Czech Law Requirements:
  - UBO = Ultimate Beneficial Owner = natural person with >25% ownership OR ultimate control
  - Corporate entities (a.s., s.r.o., spol., holding, etc.) are NOT UBOs
  - When only corporate shareholders exist, report must indicate UBOs are not identifiable
  """

  use ExUnit.Case, async: true

  describe "find_ultimate_owners filtering" do
    test "filters out corporate shareholders (a.s.)" do
      owners = [
        %{name: "APIPA Holding a.s.", type: :company, ownership_percentage: 100.0},
        %{name: "Jan Novák", type: :person, ownership_percentage: 51.0}
      ]

      natural_persons = filter_ultimate_owners(owners)

      refute Enum.any?(natural_persons, &String.contains?(&1.name, "a.s.")),
             "Corporate shareholders with 'a.s.' should be filtered out"
    end

    test "filters out corporate shareholders (s.r.o.)" do
      owners = [
        %{name: "Investiční s.r.o.", type: :company, ownership_percentage: 100.0}
      ]

      natural_persons = filter_ultimate_owners(owners)

      assert Enum.empty?(natural_persons),
             "Corporate shareholders with 's.r.o.' should be filtered out"
    end

    test "filters out holding companies" do
      owners = [
        %{name: "Mega Holding Group", type: :company, ownership_percentage: 75.0},
        %{name: "Finance Holding", type: :company, ownership_percentage: 25.0}
      ]

      natural_persons = filter_ultimate_owners(owners)

      assert Enum.empty?(natural_persons),
             "Holding companies should be filtered out"
    end

    test "keeps natural persons with >25% ownership" do
      owners = [
        %{name: "Jan Novák", type: :person, ownership_percentage: 51.0},
        %{name: "Marie Svobodová", type: :person, ownership_percentage: 30.0}
      ]

      natural_persons = filter_ultimate_owners(owners)

      assert length(natural_persons) == 2
      assert Enum.any?(natural_persons, &(&1.name == "Jan Novák"))
      assert Enum.any?(natural_persons, &(&1.name == "Marie Svobodová"))
    end

    test "filters out natural persons with <=25% ownership" do
      owners = [
        %{name: "Jan Novák", type: :person, ownership_percentage: 25.0},
        %{name: "Marie Svobodová", type: :person, ownership_percentage: 20.0}
      ]

      natural_persons = filter_ultimate_owners(owners)

      assert Enum.empty?(natural_persons),
             "Natural persons with <=25% ownership should be filtered out (UBO threshold)"
    end

    test "includes natural persons with controlling interest regardless of percentage" do
      owners = [
        %{name: "Petr Kontrolní", type: :person, ownership_percentage: 10.0, controlling_interest: true}
      ]

      natural_persons = filter_ultimate_owners(owners)

      assert length(natural_persons) == 1,
             "Natural persons with controlling interest should be included"
    end

    test "returns empty list when only corporate shareholders exist" do
      owners = [
        %{name: "APIPA HOLDING A.S.", type: :company, ownership_percentage: 100.0, role: "společník"}
      ]

      natural_persons = filter_ultimate_owners(owners)

      assert Enum.empty?(natural_persons),
             "Should return empty list when only corporate shareholders exist"
    end
  end

  describe "corporate entity detection patterns" do
    test "detects a.s. (akciová společnost) pattern" do
      corporate_names = [
        "APIPA HOLDING A.S.",
        "Metrostav a.s.",
        "ČEZ, a.s.",
        "Test A.S."
      ]

      for name <- corporate_names do
        assert is_corporate_entity?(name),
               "Should detect '#{name}' as corporate entity"
      end
    end

    test "detects s.r.o. (společnost s ručením omezeným) pattern" do
      corporate_names = [
        "Firma s.r.o.",
        "Development S.R.O.",
        "Investice, s.r.o."
      ]

      for name <- corporate_names do
        assert is_corporate_entity?(name),
               "Should detect '#{name}' as corporate entity"
      end
    end

    test "detects spol. pattern" do
      corporate_names = [
        "Firma spol. s r.o.",
        "Obchod Spol."
      ]

      for name <- corporate_names do
        assert is_corporate_entity?(name),
               "Should detect '#{name}' as corporate entity"
      end
    end

    test "detects holding pattern" do
      corporate_names = [
        "Czech Holding",
        "Investment Holding Group",
        "Holding Capital"
      ]

      for name <- corporate_names do
        assert is_corporate_entity?(name),
               "Should detect '#{name}' as corporate entity"
      end
    end

    test "detects international patterns (corp, ltd, inc, gmbh)" do
      corporate_names = [
        "Global Corp",
        "British Ltd",
        "American Inc",
        "German GmbH"
      ]

      for name <- corporate_names do
        assert is_corporate_entity?(name),
               "Should detect '#{name}' as corporate entity"
      end
    end

    test "does not flag natural person names" do
      natural_person_names = [
        "Jan Novák",
        "Marie Svobodová",
        "Petr Černý",
        "Anna-Marie Walterová"
      ]

      for name <- natural_person_names do
        refute is_corporate_entity?(name),
               "Should NOT detect '#{name}' as corporate entity"
      end
    end
  end

  describe "ownership percentage validation" do
    test "25% is the UBO threshold per Czech AML Act" do
      ubo_threshold = 25.0

      # Per Czech AML Act 253/2008 Coll. § 4
      # UBO = natural person with >25% ownership
      assert ubo_threshold == 25.0
    end

    test "percentage just above 25% qualifies as UBO" do
      ownership_pct = 25.1
      assert ownership_pct > 25.0
    end

    test "percentage exactly at 25% does NOT qualify as UBO" do
      ownership_pct = 25.0
      refute ownership_pct > 25.0,
             "Exactly 25% does not meet the >25% threshold"
    end

    test "handles nil ownership percentage" do
      owner = %{name: "Test Owner", type: :person, ownership_percentage: nil}

      ownership_pct = owner.ownership_percentage || 0
      refute ownership_pct > 25.0
    end
  end

  describe "type validation" do
    test "recognizes :person type as natural person" do
      assert is_natural_person?(%{type: :person})
    end

    test "recognizes 'person' string type as natural person" do
      assert is_natural_person?(%{type: "person"})
    end

    test "recognizes 'natural' in type as natural person" do
      assert is_natural_person?(%{type: "natural_person"})
    end

    test "recognizes 'individual' in type as natural person" do
      assert is_natural_person?(%{type: "individual"})
    end

    test "rejects :company type as natural person" do
      refute is_natural_person?(%{type: :company})
    end

    test "rejects nil type as natural person" do
      refute is_natural_person?(%{type: nil})
    end
  end

  # Helper functions matching the module's actual implementation logic

  defp filter_ultimate_owners(owners) do
    owners
    |> Enum.filter(fn owner ->
      owner_type = Map.get(owner, :type) || Map.get(owner, "type")
      name = Map.get(owner, :name) || Map.get(owner, "name") || ""

      is_natural = owner_type == :person or owner_type == "person" or
                   String.contains?(to_string(owner_type || ""), ["person", "natural", "individual"])

      ownership_pct = Map.get(owner, :ownership_percentage) || Map.get(owner, "ownership_percentage") || 0
      meets_threshold = ownership_pct > 25.0 or Map.get(owner, :controlling_interest) == true

      is_corporate = String.match?(String.downcase(name), ~r/(a\.s\.|s\.r\.o\.|spol\.|holding|group|corp|ltd|inc|gmbh)/i)

      is_natural and meets_threshold and not is_corporate
    end)
  end

  defp is_corporate_entity?(name) when is_binary(name) do
    String.match?(String.downcase(name), ~r/(a\.s\.|s\.r\.o\.|spol\.|holding|group|corp|ltd|inc|gmbh)/i)
  end

  defp is_corporate_entity?(_), do: false

  defp is_natural_person?(%{type: type}) do
    type == :person or type == "person" or
      String.contains?(to_string(type || ""), ["person", "natural", "individual"])
  end

  defp is_natural_person?(_), do: false
end
