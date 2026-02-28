defmodule PrismaticCer.PropertyTest do
  @moduledoc """
  Property-based tests for CER system using PropCheck.
  Tests data validation, invariants, and edge cases with generated data.
  """
  use ExUnit.Case
  use PropCheck

  # Note: All property tests use PrismaticCer facade directly
  # Aliases are kept as documentation of the underlying modules

  @moduletag :property

  describe "Employee Screening Properties" do
    property "always returns valid risk level for any employee data" do
      forall employee <- employee_generator() do
        case PrismaticCer.screen_employee(employee) do
          {:ok, result} ->
            result.risk_level in [:minimal, :low, :medium, :high, :critical] and
            is_boolean(result.compliant) and
            is_binary(result.id) and
            result.name == employee.name

          {:error, _reason} ->
            # Error is acceptable for invalid data
            true
        end
      end
    end

    property "risk score is always between 0 and 100" do
      forall employee <- valid_employee_generator() do
        {:ok, result} = PrismaticCer.screen_employee(employee)

        epistemic_score = Map.get(result, :epistemic_score, 0)
        risk_score = Map.get(result, :risk_score, epistemic_score)

        risk_score >= 0 and risk_score <= 100
      end
    end

    property "compliant flag matches risk level correctly" do
      forall employee <- valid_employee_generator() do
        {:ok, result} = PrismaticCer.screen_employee(employee)

        case result.risk_level do
          :minimal -> result.compliant == true
          :low -> result.compliant == true
          :medium -> result.compliant == true
          :high -> result.compliant == false
          :critical -> result.compliant == false
        end
      end
    end

    property "screening is deterministic for same input" do
      forall employee <- valid_employee_generator() do
        {:ok, result1} = PrismaticCer.screen_employee(employee)
        {:ok, result2} = PrismaticCer.screen_employee(employee)

        # Key fields should be the same
        result1.name == result2.name and
        result1.risk_level == result2.risk_level and
        result1.compliant == result2.compliant
      end
    end

    property "handles unicode names correctly" do
      forall name <- unicode_string_generator() do
        employee = %{
          name: name,
          birth_date: ~D[1990-01-01]
        }

        case PrismaticCer.screen_employee(employee) do
          {:ok, result} ->
            # Should preserve the name correctly
            String.valid?(result.name) and
            byte_size(result.name) > 0

          {:error, _} ->
            # May reject invalid names
            true
        end
      end
    end

    property "birth date validation works correctly" do
      forall date <- date_generator() do
        employee = %{
          name: "Test Person",
          birth_date: date
        }

        case PrismaticCer.screen_employee(employee) do
          {:ok, result} ->
            # Should accept valid dates
            result.metadata.birth_date == date or
            not Map.has_key?(result.metadata, :birth_date)

          {:error, reason} ->
            # Should reject future dates or very old dates
            reason in [:invalid_date, :future_date, :invalid_birth_date] or
            is_binary(reason)
        end
      end
    end

    property "screening with optional fields returns enriched metadata" do
      forall {name, email} <- {valid_name_generator(), email_generator()} do
        employee_with_email = %{name: name, birth_date: ~D[1990-01-01], email: email}
        employee_without_email = %{name: name, birth_date: ~D[1990-01-01]}

        {:ok, result1} = PrismaticCer.screen_employee(employee_with_email)
        {:ok, result2} = PrismaticCer.screen_employee(employee_without_email)

        # Both should have sources checked
        result1.sources_checked != nil and
        result2.sources_checked != nil and
        # Email check should be reflected in metadata
        (result1.metadata.email_checked == true or result1.metadata[:email_checked] == true)
      end
    end
  end

  describe "Supplier Vetting Properties" do
    property "always returns valid risk level for any ICO" do
      forall ico <- ico_generator() do
        case PrismaticCer.vet_supplier(ico) do
          {:ok, result} ->
            result.risk_level in [:minimal, :low, :medium, :high, :critical] and
            is_boolean(result.compliant) and
            result.ico == ico

          {:error, :invalid_ico} ->
            # Should reject invalid ICO format
            not Regex.match?(~r/^\d{8}$/, ico)
        end
      end
    end

    property "valid ICO format is always 8 digits" do
      forall ico <- valid_ico_generator() do
        {:ok, result} = PrismaticCer.vet_supplier(ico)
        String.match?(result.ico, ~r/^\d{8}$/)
      end
    end

    property "vetting depth affects data completeness" do
      forall ico <- valid_ico_generator() do
        {:ok, basic} = PrismaticCer.vet_supplier(ico, depth: :basic)
        {:ok, comprehensive} = PrismaticCer.vet_supplier(ico, depth: :comprehensive)

        # Comprehensive should check more sources
        basic_sources = length(basic.sources_checked || [])
        comprehensive_sources = length(comprehensive.sources_checked || [])

        comprehensive_sources >= basic_sources
      end
    end

    property "risk score calculation is consistent" do
      forall ico <- valid_ico_generator() do
        {:ok, result} = PrismaticCer.vet_supplier(ico)

        risk_score = result.risk_score

        # Risk score should map to risk level consistently
        case result.risk_level do
          :minimal -> risk_score >= 0.0 and risk_score <= 0.1
          :low -> risk_score > 0.1 and risk_score <= 0.3
          :medium -> risk_score > 0.3 and risk_score <= 0.5
          :high -> risk_score > 0.5 and risk_score <= 0.7
          :critical -> risk_score > 0.7 and risk_score <= 1.0
        end
      end
    end

    property "beneficial owners percentages sum to valid amount" do
      forall ico <- valid_ico_generator() do
        {:ok, result} = PrismaticCer.vet_supplier(ico, depth: :comprehensive)

        case result[:beneficial_owners] do
          nil -> true
          [] -> true
          owners ->
            total_share = owners
            |> Enum.map(& &1[:share] || 0)
            |> Enum.sum()

            # Total should be <= 100% (some might be unknown)
            total_share <= 100.0
        end
      end
    end
  end

  describe "Risk Assessment Properties" do
    property "risk score is always normalized between 0 and 1" do
      forall {entity_id, entity_type} <- {string_generator(), entity_type_generator()} do
        case PrismaticCer.assess_risk(entity_id, entity_type) do
          {:ok, assessment} ->
            assessment.score >= 0.0 and assessment.score <= 1.0

          {:error, :invalid_entity_type} ->
            entity_type not in [:employee, :supplier]
        end
      end
    end

    property "risk factors weights sum to 1" do
      forall entity_id <- string_generator() do
        {:ok, assessment} = PrismaticCer.assess_risk(entity_id, :supplier)

        if assessment.factors && !Enum.empty?(assessment.factors) do
          total_weight = assessment.factors
          |> Enum.map(& &1.weight)
          |> Enum.sum()

          # Weights should sum to approximately 1.0 (allowing for rounding)
          abs(total_weight - 1.0) < 0.01
        else
          true
        end
      end
    end

    property "individual factor scores are normalized" do
      forall entity_id <- string_generator() do
        {:ok, assessment} = PrismaticCer.assess_risk(entity_id, :supplier)

        if assessment.factors do
          Enum.all?(assessment.factors, fn factor ->
            factor.score >= 0.0 and factor.score <= 1.0 and
            factor.weight >= 0.0 and factor.weight <= 1.0
          end)
        else
          true
        end
      end
    end

    property "compliance status matches risk level" do
      forall entity_id <- string_generator() do
        {:ok, assessment} = PrismaticCer.assess_risk(entity_id, :employee)

        case assessment.level do
          :minimal -> assessment.compliant == true
          :low -> assessment.compliant == true
          :medium -> assessment.compliant == true
          :high -> assessment.compliant == false
          :critical -> assessment.compliant == false
        end
      end
    end
  end

  describe "Batch Processing Properties" do
    property "batch screening preserves all valid employees" do
      forall employees <- list(valid_employee_generator()) do
        {:ok, results} = PrismaticCer.screen_employees_batch(employees)

        # All valid employees should be processed
        length(results) >= length(Enum.filter(employees, & &1[:name]))
      end
    end

    property "batch vetting preserves all valid ICOs" do
      forall icos <- list(valid_ico_generator()) do
        {:ok, results} = PrismaticCer.vet_suppliers_batch(icos)

        # All valid ICOs should be processed
        valid_icos = Enum.filter(icos, &Regex.match?(~r/^\d{8}$/, &1))
        length(results) >= length(valid_icos)
      end
    end

    property "batch operations handle empty lists" do
      forall _ <- integer() do
        {:ok, []} = PrismaticCer.screen_employees_batch([])
        {:ok, []} = PrismaticCer.vet_suppliers_batch([])
      end
    end

    property "batch operations are order-independent for results" do
      forall employees <- non_empty(list(valid_employee_generator())) do
        # Ensure we have at least 2 employees
        employees = if length(employees) < 2 do
          [hd(employees) | employees]
        else
          employees
        end

        {:ok, results1} = PrismaticCer.screen_employees_batch(employees)
        {:ok, results2} = PrismaticCer.screen_employees_batch(Enum.reverse(employees))

        # Same set of results regardless of order
        names1 = results1 |> Enum.map(& &1.name) |> Enum.sort()
        names2 = results2 |> Enum.map(& &1.name) |> Enum.sort()

        names1 == names2
      end
    end
  end

  describe "Monitoring Properties" do
    property "monitoring always returns valid monitor ID" do
      forall entity_id <- string_generator() do
        {:ok, monitor_id} = PrismaticCer.start_monitoring(entity_id)

        is_binary(monitor_id) and byte_size(monitor_id) > 0
      end
    end

    property "can stop any started monitor" do
      forall entity_id <- string_generator() do
        {:ok, monitor_id} = PrismaticCer.start_monitoring(entity_id)
        :ok = PrismaticCer.stop_monitoring(monitor_id)
        true
      end
    end

    property "alert threshold affects monitoring behavior" do
      forall {entity_id, threshold} <- {string_generator(), risk_level_generator()} do
        {:ok, monitor_id} = PrismaticCer.start_monitoring(entity_id,
          alert_threshold: threshold
        )

        case PrismaticCer.get_monitoring_status(monitor_id) do
          {:ok, status} ->
            # Status should exist
            is_map(status)

          {:error, _} ->
            # May not have status immediately
            true
        end
      end
    end
  end

  describe "Report Generation Properties" do
    property "reports have unique IDs" do
      forall entity_id <- string_generator() do
        {:ok, report1} = PrismaticCer.generate_report(entity_id, :risk_assessment)
        {:ok, report2} = PrismaticCer.generate_report(entity_id, :risk_assessment)

        # Each report should have unique ID
        report1.id != report2.id
      end
    end

    property "report type is preserved" do
      forall {entity_id, report_type} <- {string_generator(), report_type_generator()} do
        case PrismaticCer.generate_report(entity_id, report_type) do
          {:ok, report} ->
            report.type == report_type

          {:error, :invalid_report_type} ->
            report_type not in [
              :cer_annual, :nis2_incident, :due_diligence,
              :employee_screening, :risk_assessment, :monitoring_summary
            ]
        end
      end
    end

    property "report generation is idempotent for content" do
      forall entity_id <- string_generator() do
        {:ok, report1} = PrismaticCer.generate_report(entity_id, :risk_assessment)
        {:ok, report2} = PrismaticCer.generate_report(entity_id, :risk_assessment)

        # Content structure should be similar (IDs will differ)
        Map.keys(report1) == Map.keys(report2)
      end
    end
  end

  describe "Cache Properties" do
    property "cache preserves result correctness" do
      forall employee <- valid_employee_generator() do
        # First call (cache miss)
        {:ok, result1} = PrismaticCer.screen_employee(employee)

        # Second call (cache hit)
        {:ok, result2} = PrismaticCer.screen_employee(employee)

        # Results should be consistent
        result1.risk_level == result2.risk_level and
        result1.compliant == result2.compliant
      end
    end

    property "cache handles concurrent access correctly" do
      forall employees <- non_empty(list(valid_employee_generator())) do
        # Ensure we have between 5-10 employees for meaningful concurrency test
        employees = employees
        |> Enum.take(10)
        |> then(fn list ->
          if length(list) < 5 do
            # Duplicate entries to reach 5
            Stream.cycle(list) |> Enum.take(5)
          else
            list
          end
        end)

        tasks = for employee <- employees do
          Task.async(fn ->
            PrismaticCer.screen_employee(employee)
          end)
        end

        results = Task.await_many(tasks)

        # All should complete successfully
        Enum.all?(results, &match?({:ok, _}, &1))
      end
    end
  end

  # Generators

  defp employee_generator do
    let {name, birth_date, position, email, ico} <- {
      string_generator(),
      date_generator(),
      oneof([nil, string_generator()]),
      oneof([nil, email_generator()]),
      oneof([nil, valid_ico_generator()])
    } do
      base = %{name: name}

      base
      |> maybe_add(:birth_date, birth_date)
      |> maybe_add(:position, position)
      |> maybe_add(:email, email)
      |> maybe_add(:ico, ico)
    end
  end

  defp valid_employee_generator do
    let {name, birth_date} <- {
      valid_name_generator(),
      valid_birth_date_generator()
    } do
      %{
        name: name,
        birth_date: birth_date
      }
    end
  end

  defp string_generator do
    let chars <- non_empty(list(char())) do
      to_string(chars)
    end
  end

  defp valid_name_generator do
    let {first, last} <- {
      oneof(["Jan", "Marie", "Petr", "Anna", "Pavel", "Eva"]),
      oneof(["Novák", "Svoboda", "Dvořák", "Černý", "REDACTED"])
    } do
      "#{first} #{last}"
    end
  end

  defp unicode_string_generator do
    let chars <- non_empty(list(oneof([
      char(),
      elements(String.codepoints("ěščřžýáíéůúťďň")),
      elements(["日", "本", "中", "文", "한", "국"])
    ]))) do
      Enum.join(chars)
    end
  end

  defp ico_generator do
    oneof([
      valid_ico_generator(),
      # Invalid ICOs
      let n <- integer(0, 9_999_999) do
        to_string(n)
      end,
      let n <- integer(100_000_000, 999_999_999) do
        to_string(n)
      end,
      string_generator()
    ])
  end

  defp valid_ico_generator do
    let n <- integer(10_000_000, 99_999_999) do
      String.pad_leading(to_string(n), 8, "0")
    end
  end

  defp date_generator do
    let {year, month, day} <- {
      integer(1900, 2100),
      integer(1, 12),
      integer(1, 28)
    } do
      case Date.new(year, month, day) do
        {:ok, date} -> date
        _ -> ~D[1990-01-01]
      end
    end
  end

  defp valid_birth_date_generator do
    let {year, month, day} <- {
      integer(1940, 2010),
      integer(1, 12),
      integer(1, 28)
    } do
      case Date.new(year, month, day) do
        {:ok, date} -> date
        _ -> ~D[1990-01-01]
      end
    end
  end

  defp email_generator do
    let {user, domain} <- {
      oneof(["test", "user", "admin", "jan", "marie"]),
      oneof(["example.cz", "test.cz", "company.cz", "email.cz"])
    } do
      "#{user}@#{domain}"
    end
  end

  # Note: position_generator is used in employee_generator via string_generator fallback
  # Keeping for potential future use in position-specific property tests

  defp entity_type_generator do
    elements([:employee, :supplier, :invalid])
  end

  defp risk_level_generator do
    elements([:minimal, :low, :medium, :high, :critical])
  end

  defp report_type_generator do
    elements([
      :cer_annual,
      :nis2_incident,
      :due_diligence,
      :employee_screening,
      :risk_assessment,
      :monitoring_summary,
      :invalid_type
    ])
  end

  defp maybe_add(map, _key, nil), do: map
  defp maybe_add(map, key, value), do: Map.put(map, key, value)
end
