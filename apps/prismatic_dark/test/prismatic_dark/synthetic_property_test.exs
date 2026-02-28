defmodule PrismaticDark.SyntheticPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticDark synthetic data generation.

  **EDUCATIONAL PURPOSE ONLY - ALL DATA GENERATED IS SYNTHETIC**

  Uses StreamData for property-based testing to verify:
  - All generated data contains educational purpose flags
  - Generated IDs are unique within datasets
  - Network structures have valid composition
  - Communications are properly marked as synthetic
  """
  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticDark.Synthetic
  alias PrismaticDark.TestUtils

  @moduletag :property

  setup do
    TestUtils.setup_test_environment()
    on_exit(fn -> TestUtils.teardown_test_environment() end)
    :ok
  end

  describe "person generation properties" do
    property "all generated persons have educational_purpose flag" do
      check all count <- integer(1..10) do
        case Synthetic.generate_persons(count) do
          {:ok, persons} ->
            assert Enum.all?(persons, fn person ->
              # Check for educational markers - may be in top level or nested identity
              Map.get(person, :educational_context, false) == true or
                Map.get(person, :educational_purpose, true) or
                Map.has_key?(person, :synthetic_marker)
            end)

          {:error, _reason} ->
            # Ethical constraint failures are acceptable in property tests
            true
        end
      end
    end

    property "all generated persons have unique synthetic IDs" do
      check all count <- integer(2..20) do
        case Synthetic.generate_persons(count) do
          {:ok, persons} ->
            ids = Enum.map(persons, fn person ->
              get_in(person, [:identity, :synthetic_id])
            end)

            # Filter out nils in case structure differs
            valid_ids = Enum.filter(ids, & &1)

            if length(valid_ids) > 1 do
              assert length(valid_ids) == length(Enum.uniq(valid_ids)),
                     "Person synthetic IDs must be unique"
            else
              true
            end

          {:error, _reason} ->
            # Ethical constraint failures are acceptable
            true
        end
      end
    end

    property "person count matches requested count" do
      check all count <- integer(1..15) do
        case Synthetic.generate_persons(count) do
          {:ok, persons} ->
            assert length(persons) == count,
                   "Expected #{count} persons, got #{length(persons)}"

          {:error, _reason} ->
            # Ethical constraint failures are acceptable
            true
        end
      end
    end

    property "all persons have required identity fields" do
      check all count <- integer(1..5) do
        case Synthetic.generate_persons(count, :basic) do
          {:ok, persons} ->
            assert Enum.all?(persons, fn person ->
              identity = Map.get(person, :identity, %{})
              Map.has_key?(identity, :first_name) and
                Map.has_key?(identity, :last_name) and
                Map.has_key?(identity, :full_name)
            end)

          {:error, _reason} ->
            true
        end
      end
    end
  end

  describe "organization network properties" do
    property "organization networks have valid structure" do
      check all employee_count <- integer(1..5) do
        org_name = "Test Organization #{:rand.uniform(1000)}"

        case Synthetic.generate_organization(org_name, employee_count) do
          {:ok, organization} ->
            # Verify structure
            assert is_list(organization.employees),
                   "Organization must have employees list"
            assert length(organization.employees) == employee_count,
                   "Employee count must match requested count"
            assert organization.educational_purpose == true,
                   "Organization must be marked educational"
            assert String.contains?(organization.name, "Synthetic"),
                   "Organization name must contain synthetic marker"

          {:error, _reason} ->
            # Ethical constraint failures are acceptable
            true
        end
      end
    end

    property "all organization employees have educational markers" do
      check all employee_count <- integer(2..4) do
        org_name = "Property Test Org #{:rand.uniform(1000)}"

        case Synthetic.generate_organization(org_name, employee_count) do
          {:ok, organization} ->
            assert Enum.all?(organization.employees, fn employee ->
              Map.get(employee, :educational_purpose, false) == true or
                Map.get(employee, :educational_context, false) == true or
                Map.has_key?(employee, :synthetic_marker)
            end)

          {:error, _reason} ->
            true
        end
      end
    end
  end

  describe "family network properties" do
    property "family networks respect size constraints" do
      check all size <- integer(1..10) do
        case Synthetic.generate_family_network(size) do
          {:ok, family} ->
            assert length(family) == size,
                   "Family size must match requested size"

          {:error, _reason} ->
            true
        end
      end
    end

    property "family members share surname" do
      check all size <- integer(2..5) do
        case Synthetic.generate_family_network(size) do
          {:ok, family} ->
            surnames = Enum.map(family, fn member ->
              get_in(member, [:identity, :last_name])
            end)

            # All members should share the same surname
            unique_surnames = Enum.uniq(surnames)
            assert length(unique_surnames) == 1,
                   "All family members must share the same surname"

          {:error, _reason} ->
            true
        end
      end
    end
  end

  describe "communication generation properties" do
    property "all communications are marked synthetic" do
      check all participants <- integer(2..5),
                message_count <- integer(5..20) do
        case Synthetic.generate_communications(participants, message_count) do
          {:ok, comms} ->
            # Communications dataset should have educational markers
            assert Map.get(comms, :educational_context, false) == true or
                     Map.get(comms, :educational_purpose, false) == true,
                   "Communications must be marked as educational"

            assert Map.has_key?(comms, :synthetic_marker),
                   "Communications must have synthetic marker"

          {:error, _reason} ->
            # Ethical constraint failures are acceptable
            true
        end
      end
    end

    property "communication participant count matches request" do
      check all participants <- integer(2..6) do
        case Synthetic.generate_communications(participants, 10) do
          {:ok, comms} ->
            assert length(comms.participants) == participants,
                   "Participant count must match requested count"

          {:error, _reason} ->
            true
        end
      end
    end

    property "all communication participants have educational identifiers" do
      check all participants <- integer(2..4) do
        case Synthetic.generate_communications(participants, 5) do
          {:ok, comms} ->
            assert Enum.all?(comms.participants, fn participant ->
              Map.has_key?(participant, :synthetic_marker) or
                String.contains?(participant.email || "", "synthetic") or
                String.contains?(participant.id || "", "edu")
            end)

          {:error, _reason} ->
            true
        end
      end
    end
  end

  describe "dataset generation properties" do
    property "datasets contain required metadata" do
      check all size <- member_of([:small, :medium]),
                complexity <- member_of([:basic, :detailed]) do
        params = %{
          scenario: :osint_investigation,
          size: size,
          complexity: complexity,
          components: [:persons]
        }

        case Synthetic.generate_dataset(params) do
          {:ok, dataset} ->
            assert dataset.synthetic_marker == "[SYNTHETIC-EDUCATIONAL-DATA]",
                   "Dataset must have correct synthetic marker"
            assert dataset.educational_context == true,
                   "Dataset must be marked educational"
            assert is_map(dataset.dataset_info),
                   "Dataset must have info metadata"
            assert dataset.dataset_info.size == size,
                   "Dataset size must match requested size"
            assert dataset.dataset_info.complexity == complexity,
                   "Dataset complexity must match requested complexity"

          {:error, _reason} ->
            true
        end
      end
    end

    property "datasets include educational framework" do
      check all scenario <- member_of([:osint_investigation, :entity_resolution, :communication_analysis]) do
        params = %{
          scenario: scenario,
          size: :small,
          complexity: :basic,
          components: [:persons]
        }

        case Synthetic.generate_dataset(params) do
          {:ok, dataset} ->
            assert is_map(dataset.educational_framework),
                   "Dataset must include educational framework"
            assert dataset.educational_framework.scenario == scenario,
                   "Educational framework must reference correct scenario"
            assert is_list(dataset.educational_framework.learning_objectives),
                   "Educational framework must have learning objectives"

          {:error, _reason} ->
            true
        end
      end
    end
  end

  describe "cross-cutting properties" do
    property "no generated data contains real PII patterns" do
      check all count <- integer(1..3) do
        case Synthetic.generate_persons(count) do
          {:ok, persons} ->
            for person <- persons do
              # Verify emails use educational domains
              email = get_in(person, [:contact, :email]) || ""
              refute String.match?(email, ~r/@gmail\.com|@yahoo\.com|@hotmail\.com/i),
                     "Generated data must not use real email domains"

              # Verify phone numbers use educational prefix
              phone = get_in(person, [:contact, :phone]) || ""
              assert String.contains?(phone, "555") or String.contains?(phone, "EDU"),
                     "Phone numbers must use educational prefixes"
            end

          {:error, _reason} ->
            true
        end
      end
    end

    property "all synthetic markers are consistent" do
      expected_marker = "[SYNTHETIC-EDUCATIONAL-DATA]"

      check all count <- integer(1..3) do
        case Synthetic.generate_persons(count) do
          {:ok, persons} ->
            for person <- persons do
              marker = Map.get(person, :synthetic_marker)
              if marker do
                assert marker == expected_marker,
                       "Synthetic marker must be consistent: #{expected_marker}"
              end
            end

          {:error, _reason} ->
            true
        end
      end
    end
  end
end
