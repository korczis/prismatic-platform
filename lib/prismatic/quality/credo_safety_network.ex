defmodule Prismatic.Quality.CredoSafetyNetwork do
  @moduledoc """
  Progressive enforcement and safety network for Credo quality gates.

  This module provides a safety network that implements progressive enforcement
  across all Credo violation categories. It prevents production deployments when
  critical violations are present while allowing development to continue with
  warnings for less critical issues.

  ## Architecture

  The safety network operates on three enforcement levels:

  - **BLOCK**: CI/CD fails, cannot merge, exit code 1-2
  - **WARN**: CI/CD passes with warnings, can merge with review, exit code 0
  - **TRACK**: Telemetry only, no enforcement, exit code 0

  ## Enforcement Rules

  Each Credo category has specific thresholds and enforcement policies:

  ```
  Category      | Priority | QDP Weight | Warn | Block | Policy
  --------------|----------|------------|------|-------|----------------
  Custom P0     | 5        | 2.0        | 0    | 0     | Zero tolerance
  Warnings      | 5        | 2.0        | 5    | 15    | Strict
  Refactoring   | 2        | 1.5        | 10   | 30    | Moderate
  Design        | 1        | 1.5        | 10   | 25    | Moderate
  Readability   | 3        | 1.0        | 20   | 50    | Lenient
  Consistency   | 4        | 1.0        | 30   | ∞     | Track only
  ```

  ## Usage

      # Get enforcement rules
      CredoSafetyNetwork.get_rules()

      # Determine enforcement level for a category
      CredoSafetyNetwork.determine_enforcement(:readability, 35)
      # => :warning

      # Calculate total QDP across all categories
      CredoSafetyNetwork.calculate_total_qdp(%{
        readability: 15,
        refactoring: 8,
        warnings: 2
      })
      # => 41.5 QDP

      # Check if CI/CD should pass
      CredoSafetyNetwork.should_pass?(%{
        readability: %{status: :warning},
        custom: %{status: :pass}
      })
      # => true

  ## Telemetry

  The safety network emits telemetry events for monitoring:

  - `[:prismatic, :quality, :credo, :safety_network, :evaluation]`
  - `[:prismatic, :quality, :credo, :safety_network, :enforcement]`
  - `[:prismatic, :quality, :credo, :safety_network, :qdp_calculation]`
  """

  @enforcement_rules %{
    readability: %{
      block_threshold: 50,
      warn_threshold: 20,
      priority: 3,
      qdp_weight: 1.0,
      description: "Code readability violations",
      policy: "lenient"
    },
    refactoring: %{
      block_threshold: 30,
      warn_threshold: 10,
      priority: 2,
      qdp_weight: 1.5,
      description: "Refactoring opportunities",
      policy: "moderate"
    },
    warnings: %{
      block_threshold: 15,
      warn_threshold: 5,
      priority: 5,
      qdp_weight: 2.0,
      description: "Warning-level violations",
      policy: "strict"
    },
    consistency: %{
      block_threshold: nil,  # Never block
      warn_threshold: 30,
      priority: 4,
      qdp_weight: 1.0,
      description: "Code consistency violations",
      policy: "track_only"
    },
    design: %{
      block_threshold: 25,
      warn_threshold: 10,
      priority: 1,
      qdp_weight: 1.5,
      description: "Design-level violations",
      policy: "moderate"
    },
    custom: %{
      block_threshold: 0,  # Zero tolerance
      warn_threshold: 0,
      priority: 5,
      qdp_weight: 2.0,
      description: "Custom P0 checks",
      policy: "zero_tolerance"
    }
  }

  @doc """
  Get all enforcement rules for Credo categories.

  Returns a map of category atoms to rule configurations.

  ## Examples

      iex> CredoSafetyNetwork.get_rules()
      %{
        readability: %{block_threshold: 50, warn_threshold: 20, ...},
        ...
      }
  """
  @spec get_rules() :: map()
  def get_rules do
    @enforcement_rules
  end

  @doc """
  Get enforcement rules for a specific category.

  ## Examples

      iex> CredoSafetyNetwork.get_category_rules(:readability)
      %{block_threshold: 50, warn_threshold: 20, priority: 3, ...}

      iex> CredoSafetyNetwork.get_category_rules(:invalid)
      nil
  """
  @spec get_category_rules(atom()) :: map() | nil
  def get_category_rules(category) when is_atom(category) do
    Map.get(@enforcement_rules, category)
  end

  @doc """
  Determine the enforcement level for a specific category and violation count.

  Returns one of: `:pass`, `:track`, `:warning`, `:fail`

  ## Examples

      iex> CredoSafetyNetwork.determine_enforcement(:readability, 0)
      :pass

      iex> CredoSafetyNetwork.determine_enforcement(:readability, 15)
      :track

      iex> CredoSafetyNetwork.determine_enforcement(:readability, 25)
      :warning

      iex> CredoSafetyNetwork.determine_enforcement(:readability, 55)
      :fail

      iex> CredoSafetyNetwork.determine_enforcement(:custom, 1)
      :fail  # Zero tolerance for custom checks
  """
  @spec determine_enforcement(atom(), non_neg_integer()) :: :pass | :track | :warning | :fail
  def determine_enforcement(category, violation_count) when is_atom(category) and is_integer(violation_count) do
    case get_category_rules(category) do
      nil ->
        :pass

      %{block_threshold: block, warn_threshold: warn} ->
        cond do
          block != nil && violation_count >= block -> :fail
          violation_count >= warn -> :warning
          violation_count > 0 -> :track
          true -> :pass
        end
    end
  end

  @doc """
  Calculate Quality Debt Points (QDP) for a specific category.

  ## Examples

      iex> CredoSafetyNetwork.calculate_qdp(:readability, 10)
      10.0

      iex> CredoSafetyNetwork.calculate_qdp(:refactoring, 10)
      15.0

      iex> CredoSafetyNetwork.calculate_qdp(:warnings, 5)
      10.0
  """
  @spec calculate_qdp(atom(), non_neg_integer()) :: float()
  def calculate_qdp(category, violation_count) when is_atom(category) and is_integer(violation_count) do
    case get_category_rules(category) do
      nil -> 0.0
      %{qdp_weight: weight} -> violation_count * weight
    end
  end

  @doc """
  Calculate total Quality Debt Points across all categories.

  ## Examples

      iex> CredoSafetyNetwork.calculate_total_qdp(%{
      ...>   readability: 10,
      ...>   refactoring: 5,
      ...>   warnings: 2
      ...> })
      24.5
  """
  @spec calculate_total_qdp(map()) :: float()
  def calculate_total_qdp(violation_counts) when is_map(violation_counts) do
    violation_counts
    |> Enum.reduce(0.0, fn {category, count}, acc ->
      acc + calculate_qdp(category, count)
    end)
  end

  @doc """
  Determine if CI/CD should pass based on category results.

  Returns `true` if all categories are either :pass, :track, or :warning.
  Returns `false` if any category has :fail status.

  ## Examples

      iex> CredoSafetyNetwork.should_pass?(%{
      ...>   readability: %{status: :warning},
      ...>   warnings: %{status: :pass}
      ...> })
      true

      iex> CredoSafetyNetwork.should_pass?(%{
      ...>   custom: %{status: :fail}
      ...> })
      false
  """
  @spec should_pass?(map()) :: boolean()
  def should_pass?(category_results) when is_map(category_results) do
    not Enum.any?(category_results, fn {_category, result} ->
      Map.get(result, :status) == :fail
    end)
  end

  @doc """
  Calculate the overall exit code based on category results.

  - 0: All checks passed or only warnings/tracking
  - 1: Standard violations (readability, refactoring, design)
  - 2: Critical violations (custom P0, warnings)

  ## Examples

      iex> CredoSafetyNetwork.calculate_exit_code(%{
      ...>   readability: %{status: :warning}
      ...> })
      0

      iex> CredoSafetyNetwork.calculate_exit_code(%{
      ...>   readability: %{status: :fail}
      ...> })
      1

      iex> CredoSafetyNetwork.calculate_exit_code(%{
      ...>   custom: %{status: :fail}
      ...> })
      2
  """
  @spec calculate_exit_code(map()) :: 0 | 1 | 2
  def calculate_exit_code(category_results) when is_map(category_results) do
    critical_categories = [:custom, :warnings]

    # Check for critical failures
    critical_failure? =
      Enum.any?(category_results, fn {category, result} ->
        category in critical_categories && Map.get(result, :status) == :fail
      end)

    # Check for any failures
    any_failure? =
      Enum.any?(category_results, fn {_category, result} ->
        Map.get(result, :status) == :fail
      end)

    cond do
      critical_failure? -> 2
      any_failure? -> 1
      true -> 0
    end
  end

  @doc """
  Generate a comprehensive safety network report.

  ## Examples

      iex> CredoSafetyNetwork.generate_report(%{
      ...>   readability: %{violation_count: 15, status: :track},
      ...>   warnings: %{violation_count: 0, status: :pass}
      ...> })
      %{
        total_violations: 15,
        total_qdp: 15.0,
        enforcement_summary: %{pass: 1, track: 1, warning: 0, fail: 0},
        should_pass: true,
        exit_code: 0,
        categories: [...]
      }
  """
  @spec generate_report(map()) :: map()
  def generate_report(category_results) when is_map(category_results) do
    total_violations =
      category_results
      |> Enum.reduce(0, fn {_category, result}, acc ->
        acc + Map.get(result, :violation_count, 0)
      end)

    violation_counts =
      category_results
      |> Enum.map(fn {category, result} ->
        {category, Map.get(result, :violation_count, 0)}
      end)
      |> Enum.into(%{})

    total_qdp = calculate_total_qdp(violation_counts)

    enforcement_summary =
      category_results
      |> Enum.reduce(%{pass: 0, track: 0, warning: 0, fail: 0}, fn {_category, result}, acc ->
        status = Map.get(result, :status, :pass)
        Map.update(acc, status, 1, &(&1 + 1))
      end)

    %{
      total_violations: total_violations,
      total_qdp: total_qdp,
      enforcement_summary: enforcement_summary,
      should_pass: should_pass?(category_results),
      exit_code: calculate_exit_code(category_results),
      categories: format_category_details(category_results)
    }
  end

  defp format_category_details(category_results) do
    category_results
    |> Enum.map(fn {category, result} ->
      rules = get_category_rules(category)
      violation_count = Map.get(result, :violation_count, 0)
      qdp = calculate_qdp(category, violation_count)

      %{
        category: category,
        violations: violation_count,
        qdp: qdp,
        status: Map.get(result, :status, :pass),
        priority: rules[:priority],
        policy: rules[:policy],
        thresholds: %{
          warn: rules[:warn_threshold],
          block: rules[:block_threshold]
        }
      }
    end)
    |> Enum.sort_by(& &1[:priority], :desc)
  end

  @doc """
  Emit telemetry event for safety network evaluation.
  """
  @spec emit_telemetry(map()) :: :ok
  def emit_telemetry(category_results) when is_map(category_results) do
    report = generate_report(category_results)

    :telemetry.execute(
      [:prismatic, :quality, :credo, :safety_network, :evaluation],
      %{
        total_violations: report.total_violations,
        total_qdp: report.total_qdp,
        exit_code: report.exit_code
      },
      %{
        enforcement_summary: report.enforcement_summary,
        should_pass: report.should_pass,
        categories: report.categories,
        timestamp: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
      }
    )

    :ok
  end
end
