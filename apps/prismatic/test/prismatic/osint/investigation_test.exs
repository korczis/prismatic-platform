defmodule Prismatic.OSINT.InvestigationTest do
  @moduledoc """
  Comprehensive test suite for Investigation schema.

  Tests all functionality including:
  - Schema validation and constraints
  - Changeset creation and updates
  - Status transitions and business logic
  - Field validations and error handling
  - Search keyword extraction
  - Backward compatibility functions

  Following the principle: "what is not covered by test cannot be considered to be done"
  """

  use Prismatic.DataCase, async: true

  alias Prismatic.OSINT.Investigation

  describe "changeset/2" do
    test "creates valid changeset with required fields" do
      attrs = %{
        target_type: :email,
        target_value: "test@example.com"
      }

      changeset = Investigation.changeset(%Investigation{}, attrs)

      assert changeset.valid?
      assert get_change(changeset, :target_type) == :email
      assert get_change(changeset, :target_value) == "test@example.com"
      # Should use default
      assert get_change(changeset, :status) == nil
    end

    test "validates required fields" do
      changeset = Investigation.changeset(%Investigation{}, %{})

      refute changeset.valid?
      assert %{target_type: ["can't be blank"]} = errors_on(changeset)
      assert %{target_value: ["can't be blank"]} = errors_on(changeset)
    end

    test "validates target_value length" do
      # Test minimum length
      attrs = %{target_type: :email, target_value: ""}
      changeset = Investigation.changeset(%Investigation{}, attrs)
      refute changeset.valid?
      assert %{target_value: ["can't be blank"]} = errors_on(changeset)

      # Test maximum length (over 500 characters)
      long_value = String.duplicate("a", 501)
      attrs = %{target_type: :email, target_value: long_value}
      changeset = Investigation.changeset(%Investigation{}, attrs)
      refute changeset.valid?
      assert %{target_value: ["should be at most 500 character(s)"]} = errors_on(changeset)

      # Test valid length
      attrs = %{target_type: :email, target_value: "valid@example.com"}
      changeset = Investigation.changeset(%Investigation{}, attrs)
      assert changeset.valid?
    end

    test "validates risk_score range" do
      # Test negative value
      attrs = %{target_type: :email, target_value: "test@example.com", risk_score: -1}
      changeset = Investigation.changeset(%Investigation{}, attrs)
      refute changeset.valid?
      assert %{risk_score: ["must be greater than or equal to 0"]} = errors_on(changeset)

      # Test over 100
      attrs = %{target_type: :email, target_value: "test@example.com", risk_score: 101}
      changeset = Investigation.changeset(%Investigation{}, attrs)
      refute changeset.valid?
      assert %{risk_score: ["must be less than or equal to 100"]} = errors_on(changeset)

      # Test valid values
      attrs = %{target_type: :email, target_value: "test@example.com", risk_score: 50}
      changeset = Investigation.changeset(%Investigation{}, attrs)
      assert changeset.valid?
    end

    test "validates confidence_score range" do
      # Test negative value
      attrs = %{target_type: :email, target_value: "test@example.com", confidence_score: -1}
      changeset = Investigation.changeset(%Investigation{}, attrs)
      refute changeset.valid?
      assert %{confidence_score: ["must be greater than or equal to 0"]} = errors_on(changeset)

      # Test over 100
      attrs = %{target_type: :email, target_value: "test@example.com", confidence_score: 101}
      changeset = Investigation.changeset(%Investigation{}, attrs)
      refute changeset.valid?
      assert %{confidence_score: ["must be less than or equal to 100"]} = errors_on(changeset)

      # Test valid values
      attrs = %{target_type: :email, target_value: "test@example.com", confidence_score: 85}
      changeset = Investigation.changeset(%Investigation{}, attrs)
      assert changeset.valid?
    end

    test "validates enum fields" do
      # Valid target_type
      valid_types = [
        :email,
        :domain,
        :person,
        :company,
        :ip,
        :phone,
        :address,
        :social_profile,
        :cryptocurrency,
        :document,
        :other
      ]

      for type <- valid_types do
        attrs = %{target_type: type, target_value: "test"}
        changeset = Investigation.changeset(%Investigation{}, attrs)
        assert changeset.valid?, "#{type} should be valid"
      end

      # Invalid target_type
      attrs = %{target_type: :invalid, target_value: "test"}
      changeset = Investigation.changeset(%Investigation{}, attrs)
      refute changeset.valid?
      assert %{target_type: ["is invalid"]} = errors_on(changeset)

      # Valid status
      valid_statuses = [
        :created,
        :pending,
        :in_progress,
        :completed,
        :failed,
        :cancelled,
        :archived
      ]

      for status <- valid_statuses do
        attrs = %{target_type: :email, target_value: "test", status: status}
        changeset = Investigation.changeset(%Investigation{}, attrs)
        assert changeset.valid?, "#{status} should be valid"
      end

      # Valid priority
      valid_priorities = [:low, :normal, :high, :critical, :emergency]

      for priority <- valid_priorities do
        attrs = %{target_type: :email, target_value: "test", priority: priority}
        changeset = Investigation.changeset(%Investigation{}, attrs)
        assert changeset.valid?, "#{priority} should be valid"
      end
    end

    test "generates search keywords automatically" do
      attrs = %{target_type: :email, target_value: "john.doe@example.com"}
      changeset = Investigation.changeset(%Investigation{}, attrs)

      keywords = get_change(changeset, :search_keywords)
      assert "john" in keywords
      assert "doe" in keywords
      assert "example" in keywords
      assert "com" in keywords
    end

    test "extracts keywords from complex email addresses" do
      attrs = %{
        target_type: :email,
        target_value: "first.last-name@sub-domain.example-site.co.uk"
      }

      changeset = Investigation.changeset(%Investigation{}, attrs)

      keywords = get_change(changeset, :search_keywords)
      assert "first" in keywords
      assert "last" in keywords
      assert "name" in keywords
      assert "sub" in keywords
      assert "domain" in keywords
      assert "example" in keywords
      assert "site" in keywords
      assert "co" in keywords
      assert "uk" in keywords
    end

    test "handles unique constraint on case_number" do
      # This would be tested in integration tests with actual database
      # Here we verify the constraint is defined in the changeset
      changeset =
        Investigation.changeset(%Investigation{}, %{
          target_type: :email,
          target_value: "test@example.com",
          case_number: "CASE-2024-123456"
        })

      assert changeset.valid?
      # unique_constraint would only be triggered during database insert
    end

    test "accepts all optional fields" do
      attrs = %{
        target_type: :person,
        target_value: "John Doe",
        case_number: "CASE-2024-123456",
        target_metadata: %{"age" => 30},
        status: :in_progress,
        priority: :high,
        classification: :confidential,
        operation_profile: :comprehensive,
        operation_depth: "deep",
        modules: ["module1", "module2"],
        results: %{"found" => true},
        metadata: %{"source" => "manual"},
        risk_score: 75,
        confidence_score: 90,
        search_keywords: ["john", "doe"],
        tags: ["vip", "priority"],
        created_by: Ecto.UUID.generate(),
        organization_id: Ecto.UUID.generate(),
        started_at: DateTime.utc_now(),
        completed_at: DateTime.utc_now()
      }

      changeset = Investigation.changeset(%Investigation{}, attrs)
      assert changeset.valid?

      # Verify all fields are set
      for {key, value} <- attrs do
        if key == :search_keywords do
          # Keywords are auto-generated, so check they contain original values
          generated = get_change(changeset, key)
          assert generated != nil
        else
          assert get_change(changeset, key) == value
        end
      end
    end
  end

  describe "update_changeset/2" do
    test "allows updating permitted fields" do
      investigation = %Investigation{
        target_type: :email,
        target_value: "test@example.com",
        status: :created
      }

      attrs = %{
        status: :in_progress,
        priority: :high,
        results: %{"progress" => 50},
        risk_score: 30
      }

      changeset = Investigation.update_changeset(investigation, attrs)
      assert changeset.valid?

      assert get_change(changeset, :status) == :in_progress
      assert get_change(changeset, :priority) == :high
      assert get_change(changeset, :results) == %{"progress" => 50}
      assert get_change(changeset, :risk_score) == 30
    end

    test "does not allow updating target information" do
      investigation = %Investigation{
        target_type: :email,
        target_value: "test@example.com"
      }

      attrs = %{
        # Should not be allowed
        target_type: :person,
        # Should not be allowed
        target_value: "new value"
      }

      changeset = Investigation.update_changeset(investigation, attrs)

      # These fields should not be in the changeset
      assert get_change(changeset, :target_type) == nil
      assert get_change(changeset, :target_value) == nil
    end

    test "validates status transitions" do
      investigation = %Investigation{status: :created}

      # Valid transition
      changeset = Investigation.update_changeset(investigation, %{status: :pending})
      assert changeset.valid?

      # Invalid transition
      changeset = Investigation.update_changeset(investigation, %{status: :completed})
      refute changeset.valid?

      assert %{status: ["invalid status transition from created to completed"]} =
               errors_on(changeset)
    end
  end

  describe "start_changeset/1" do
    test "marks investigation as started" do
      investigation = %Investigation{status: :created}
      changeset = Investigation.start_changeset(investigation)

      assert changeset.valid?
      assert get_change(changeset, :status) == :in_progress
      assert get_change(changeset, :started_at) != nil

      # Verify timestamp is recent
      started_at = get_change(changeset, :started_at)
      assert DateTime.diff(DateTime.utc_now(), started_at) < 5
    end
  end

  describe "complete_changeset/2" do
    test "marks investigation as completed without results" do
      investigation = %Investigation{status: :in_progress}
      changeset = Investigation.complete_changeset(investigation)

      assert changeset.valid?
      assert get_change(changeset, :status) == :completed
      assert get_change(changeset, :completed_at) != nil
      assert get_change(changeset, :results) == %{}
    end

    test "marks investigation as completed with results" do
      investigation = %Investigation{status: :in_progress}
      results = %{"entities_found" => 5, "data_points" => 123}
      changeset = Investigation.complete_changeset(investigation, results)

      assert changeset.valid?
      assert get_change(changeset, :status) == :completed
      assert get_change(changeset, :completed_at) != nil
      assert get_change(changeset, :results) == results
    end
  end

  describe "fail_changeset/2" do
    test "marks investigation as failed without error info" do
      investigation = %Investigation{
        status: :in_progress,
        metadata: %{"existing" => "data"}
      }

      changeset = Investigation.fail_changeset(investigation)

      assert changeset.valid?
      assert get_change(changeset, :status) == :failed
      assert get_change(changeset, :completed_at) != nil

      updated_metadata = get_change(changeset, :metadata)
      assert updated_metadata["existing"] == "data"
      assert updated_metadata["error"] == %{}
    end

    test "marks investigation as failed with error info" do
      investigation = %Investigation{
        status: :in_progress,
        metadata: %{"source" => "api"}
      }

      error_info = %{"type" => "network_error", "message" => "Connection timeout"}
      changeset = Investigation.fail_changeset(investigation, error_info)

      assert changeset.valid?
      assert get_change(changeset, :status) == :failed

      updated_metadata = get_change(changeset, :metadata)
      assert updated_metadata["source"] == "api"
      assert updated_metadata["error"] == error_info
    end
  end

  describe "status transitions validation" do
    test "valid transitions from created" do
      investigation = %Investigation{status: :created}

      valid_transitions = [:pending, :in_progress, :cancelled]

      for new_status <- valid_transitions do
        changeset = Investigation.update_changeset(investigation, %{status: new_status})
        assert changeset.valid?, "Transition from :created to #{new_status} should be valid"
      end
    end

    test "valid transitions from pending" do
      investigation = %Investigation{status: :pending}

      valid_transitions = [:in_progress, :cancelled]

      for new_status <- valid_transitions do
        changeset = Investigation.update_changeset(investigation, %{status: new_status})
        assert changeset.valid?, "Transition from :pending to #{new_status} should be valid"
      end
    end

    test "valid transitions from in_progress" do
      investigation = %Investigation{status: :in_progress}

      valid_transitions = [:completed, :failed, :cancelled]

      for new_status <- valid_transitions do
        changeset = Investigation.update_changeset(investigation, %{status: new_status})
        assert changeset.valid?, "Transition from :in_progress to #{new_status} should be valid"
      end
    end

    test "valid transitions from completed" do
      investigation = %Investigation{status: :completed}

      changeset = Investigation.update_changeset(investigation, %{status: :archived})
      assert changeset.valid?
    end

    test "valid transitions from failed" do
      investigation = %Investigation{status: :failed}

      valid_transitions = [:pending, :archived]

      for new_status <- valid_transitions do
        changeset = Investigation.update_changeset(investigation, %{status: new_status})
        assert changeset.valid?, "Transition from :failed to #{new_status} should be valid"
      end
    end

    test "valid transitions from cancelled" do
      investigation = %Investigation{status: :cancelled}

      changeset = Investigation.update_changeset(investigation, %{status: :archived})
      assert changeset.valid?
    end

    test "invalid transitions" do
      # Test some invalid transitions
      invalid_cases = [
        {:created, :completed},
        {:created, :failed},
        {:created, :archived},
        {:pending, :completed},
        {:pending, :failed},
        {:pending, :archived},
        {:completed, :created},
        {:completed, :pending},
        {:completed, :in_progress},
        {:archived, :created},
        {:archived, :pending}
      ]

      for {from_status, to_status} <- invalid_cases do
        investigation = %Investigation{status: from_status}
        changeset = Investigation.update_changeset(investigation, %{status: to_status})

        refute changeset.valid?,
               "Transition from #{from_status} to #{to_status} should be invalid"

        assert %{status: [error_msg]} = errors_on(changeset)
        assert error_msg =~ "invalid status transition"
      end
    end
  end

  describe "backward compatibility functions" do
    test "create_changeset/1" do
      attrs = %{target_type: :email, target_value: "test@example.com"}
      changeset = Investigation.create_changeset(attrs)

      assert changeset.valid?
      assert get_change(changeset, :target_type) == :email
    end

    test "status_changeset/2" do
      investigation = %Investigation{status: :created}
      attrs = %{status: :pending}
      changeset = Investigation.status_changeset(investigation, attrs)

      assert changeset.valid?
      assert get_change(changeset, :status) == :pending
    end

    test "mark_running/1" do
      investigation = %Investigation{status: :pending}
      changeset = Investigation.mark_running(investigation)

      assert changeset.valid?
      assert get_change(changeset, :status) == :in_progress
      assert get_change(changeset, :started_at) != nil
    end

    test "mark_completed/1" do
      investigation = %Investigation{status: :in_progress}
      changeset = Investigation.mark_completed(investigation)

      assert changeset.valid?
      assert get_change(changeset, :status) == :completed
      assert get_change(changeset, :completed_at) != nil
    end

    test "mark_failed/2" do
      investigation = %Investigation{
        status: :in_progress,
        metadata: %{}
      }

      changeset = Investigation.mark_failed(investigation, "Network error")

      assert changeset.valid?
      assert get_change(changeset, :status) == :failed
      assert get_change(changeset, :completed_at) != nil

      updated_metadata = get_change(changeset, :metadata)
      assert updated_metadata["error"] == %{error: "Network error"}
    end
  end

  describe "keyword extraction" do
    test "extract_keywords/1 handles email addresses" do
      keywords = call_private_function(:extract_keywords, ["user@domain.com"])
      assert keywords == ["user", "domain", "com"]
    end

    test "extract_keywords/1 handles domains" do
      keywords = call_private_function(:extract_keywords, ["subdomain.example-site.co.uk"])
      assert keywords == ["subdomain", "example", "site", "co", "uk"]
    end

    test "extract_keywords/1 handles person names" do
      keywords = call_private_function(:extract_keywords, ["John-Paul Smith Jr."])
      assert keywords == ["john", "paul", "smith", "jr"]
    end

    test "extract_keywords/1 handles IP addresses" do
      keywords = call_private_function(:extract_keywords, ["192.168.1.1"])
      assert keywords == ["192", "168", "1", "1"]
    end

    test "extract_keywords/1 removes duplicates" do
      keywords = call_private_function(:extract_keywords, ["test@test.test"])
      assert keywords == ["test"]
    end

    test "extract_keywords/1 handles empty strings" do
      keywords = call_private_function(:extract_keywords, [""])
      assert keywords == []
    end

    test "extract_keywords/1 converts to lowercase" do
      keywords = call_private_function(:extract_keywords, ["UPPERCASE@DOMAIN.COM"])
      assert keywords == ["uppercase", "domain", "com"]
    end
  end

  describe "schema associations" do
    test "has correct associations defined" do
      # Test that associations are defined (structure test)
      schema = Investigation.__schema__(:associations)

      assert :commercial_register_results in schema
      assert :isir_proceedings in schema
      assert :court_cases in schema
      assert :enforcement_proceedings in schema
    end

    test "primary key is binary_id" do
      assert Investigation.__schema__(:primary_key) == [:id]
      assert Investigation.__schema__(:type, :id) == :binary_id
    end

    test "foreign key type is binary_id" do
      # This ensures all foreign keys use UUID format
      assert Investigation.__schema__(:type, :created_by) == :binary_id
      assert Investigation.__schema__(:type, :organization_id) == :binary_id
    end
  end

  describe "field types and defaults" do
    test "has correct field types" do
      assert Investigation.__schema__(:type, :case_number) == :string

      assert Investigation.__schema__(:type, :target_type) ==
               {:parameterized, Ecto.Enum, %{mappings: _, on_dump: _, on_load: _, type: :string}}

      assert Investigation.__schema__(:type, :target_metadata) == :map
      assert Investigation.__schema__(:type, :results) == :map
      assert Investigation.__schema__(:type, :modules) == {:array, :string}
      assert Investigation.__schema__(:type, :search_keywords) == {:array, :string}
      assert Investigation.__schema__(:type, :tags) == {:array, :string}
    end

    test "has correct default values" do
      investigation = %Investigation{}

      assert investigation.target_metadata == %{}
      assert investigation.results == %{}
      assert investigation.modules == []
      assert investigation.search_keywords == []
      assert investigation.tags == []
      assert investigation.risk_score == 0
      assert investigation.confidence_score == 0
      assert investigation.status == :created
      assert investigation.priority == :normal
      assert investigation.classification == :internal
      assert investigation.operation_profile == :standard
    end
  end

  describe "data integrity" do
    test "validates required fields are actually required in database" do
      # This would fail at database level for NOT NULL constraints
      changeset =
        Investigation.changeset(%Investigation{}, %{
          target_type: :email,
          target_value: "test@example.com"
        })

      assert changeset.valid?

      # Test that removing required fields makes it invalid
      invalid_changeset =
        Investigation.changeset(%Investigation{}, %{
          target_type: :email
          # Missing target_value
        })

      refute invalid_changeset.valid?
    end
  end

  # Helper functions

  defp call_private_function(function_name, args) do
    apply(Investigation, function_name, args)
  end

  defp get_change(changeset, field) do
    Ecto.Changeset.get_change(changeset, field)
  end

  defp errors_on(changeset) do
    Ecto.Changeset.traverse_errors(changeset, fn {message, opts} ->
      Regex.replace(~r"%{(\w+)}", message, fn _, key ->
        opts |> Keyword.get(String.to_existing_atom(key), key) |> to_string()
      end)
    end)
  end
end
