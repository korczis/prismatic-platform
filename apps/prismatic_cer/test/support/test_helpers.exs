defmodule PrismaticCer.TestHelpers do
  @moduledoc """
  Shared test helpers and utilities for CER testing.
  Provides mock data, fixtures, and common assertions.
  """

  alias PrismaticCer.Risk
  alias PrismaticCer.Screening
  alias PrismaticCer.Vetting

  # Test Data Fixtures

  @doc """
  Returns a list of valid test employees with Czech names.
  """
  def test_employees do
    [
      %{
        name: "Jan Novák",
        birth_date: ~D[1985-03-15],
        position: "IT Administrator",
        access_level: :critical,
        email: "jan.novak@example.cz"
      },
      %{
        name: "Marie Svobodová",
        birth_date: ~D[1990-07-20],
        position: "Security Analyst",
        access_level: :elevated,
        email: "marie.svobodova@example.cz"
      },
      %{
        name: "Petr Dvořák",
        birth_date: ~D[1978-11-02],
        position: "Network Engineer",
        access_level: :standard,
        email: "petr.dvorak@example.cz"
      },
      %{
        name: "Eva Černá",
        birth_date: ~D[1995-05-18],
        position: "Junior Developer",
        access_level: :minimal,
        email: "eva.cerna@example.cz"
      },
      %{
        name: "Pavel REDACTED",
        birth_date: ~D[1982-09-30],
        position: "Database Administrator",
        access_level: :critical,
        email: "pavel.REDACTED@example.cz"
      }
    ]
  end

  @doc """
  Returns a list of real Czech companies for testing.
  """
  def test_companies do
    [
      %{
        ico: "47124547",
        name: "Microsoft s.r.o.",
        type: :technology,
        expected_status: :active
      },
      %{
        ico: "70994226",
        name: "České dráhy, a.s.",
        type: :transport,
        expected_status: :active,
        critical_infrastructure: true
      },
      %{
        ico: "45274649",
        name: "ČEZ, a. s.",
        type: :energy,
        expected_status: :active,
        critical_infrastructure: true
      },
      %{
        ico: "26185610",
        name: "Škoda Auto a.s.",
        type: :manufacturing,
        expected_status: :active
      },
      %{
        ico: "45317054",
        name: "Komerční banka, a.s.",
        type: :banking,
        expected_status: :active,
        critical_infrastructure: true
      }
    ]
  end

  @doc """
  Generates a random valid ICO (8 digits).
  """
  def generate_ico do
    :rand.uniform(89_999_999) + 10_000_000
    |> to_string()
    |> String.pad_leading(8, "0")
  end

  @doc """
  Generates a random Czech name.
  """
  def generate_czech_name do
    first_names = ["Jan", "Petr", "Pavel", "Tomáš", "Martin", "Marie", "Eva", "Anna", "Tereza", "Kateřina"]
    last_names = ["Novák", "Svoboda", "Dvořák", "Černý", "REDACTED", "Krejčí", "Horák", "Němec", "Pospíšil", "Marek"]

    "#{Enum.random(first_names)} #{Enum.random(last_names)}"
  end

  @doc """
  Creates a mock screening result for testing.
  """
  def mock_screening_result(opts \\ []) do
    %Screening.Result{
      id: Keyword.get(opts, :id, "SCR-#{:rand.uniform(999999)}"),
      name: Keyword.get(opts, :name, generate_czech_name()),
      risk_level: Keyword.get(opts, :risk_level, Enum.random([:minimal, :low, :medium])),
      compliant: Keyword.get(opts, :compliant, true),
      epistemic_score: Keyword.get(opts, :epistemic_score, :rand.uniform(100)),
      confidence_level: Keyword.get(opts, :confidence_level, 0.75 + :rand.uniform() * 0.24),
      findings: Keyword.get(opts, :findings, []),
      sources_checked: Keyword.get(opts, :sources_checked, ["isir", "court_cases", "executors"]),
      metadata: Keyword.get(opts, :metadata, %{}),
      screened_at: Keyword.get(opts, :screened_at, DateTime.utc_now())
    }
  end

  @doc """
  Creates a mock vetting result for testing.
  """
  def mock_vetting_result(opts \\ []) do
    ico = Keyword.get(opts, :ico, generate_ico())

    %Vetting.Result{
      ico: ico,
      company_name: Keyword.get(opts, :company_name, "Test Company #{ico} s.r.o."),
      risk_score: Keyword.get(opts, :risk_score, :rand.uniform()),
      risk_level: Keyword.get(opts, :risk_level, Enum.random([:minimal, :low, :medium])),
      compliant: Keyword.get(opts, :compliant, true),
      legal_form: Keyword.get(opts, :legal_form, "s.r.o."),
      status: Keyword.get(opts, :status, "active"),
      founded: Keyword.get(opts, :founded, ~D[2010-01-01]),
      address: Keyword.get(opts, :address, %{
        street: "Václavské náměstí 1",
        city: "Praha",
        postal_code: "110 00"
      }),
      beneficial_owners: Keyword.get(opts, :beneficial_owners, []),
      legal_issues: Keyword.get(opts, :legal_issues, []),
      financial_health: Keyword.get(opts, :financial_health, %{status: :good}),
      sources_checked: Keyword.get(opts, :sources_checked, ["ares", "isir", "or"]),
      metadata: Keyword.get(opts, :metadata, %{}),
      vetted_at: Keyword.get(opts, :vetted_at, DateTime.utc_now())
    }
  end

  @doc """
  Creates a mock risk assessment for testing.
  """
  def mock_risk_assessment(opts \\ []) do
    score = Keyword.get(opts, :score, :rand.uniform())

    level = case score do
      s when s <= 0.1 -> :minimal
      s when s <= 0.3 -> :low
      s when s <= 0.5 -> :medium
      s when s <= 0.7 -> :high
      _ -> :critical
    end

    %Risk.Assessment{
      score: score,
      level: Keyword.get(opts, :level, level),
      compliant: Keyword.get(opts, :compliant, score <= 0.5),
      factors: Keyword.get(opts, :factors, [
        %{name: :legal, score: :rand.uniform(), weight: 0.3},
        %{name: :financial, score: :rand.uniform(), weight: 0.3},
        %{name: :operational, score: :rand.uniform(), weight: 0.2},
        %{name: :compliance, score: :rand.uniform(), weight: 0.2}
      ]),
      recommendations: Keyword.get(opts, :recommendations, generate_recommendations(level)),
      assessed_at: Keyword.get(opts, :assessed_at, DateTime.utc_now())
    }
  end

  @doc """
  Creates mock findings for testing.
  """
  def mock_findings(count \\ 3) do
    finding_types = [:insolvency, :court_case, :execution, :bankruptcy, :fraud, :sanction]
    sources = [:isir, :court_records, :executors, :media, :sanctions_list]
    severities = [:low, :medium, :high, :critical]

    for _i <- 1..count do
      %{
        source: Enum.random(sources),
        type: Enum.random(finding_types),
        severity: Enum.random(severities),
        description: "Mock finding description",
        data: %{
          case_number: "#{:rand.uniform(100)} C #{:rand.uniform(999)}/2025",
          date: Date.add(Date.utc_today(), -:rand.uniform(365))
        }
      }
    end
  end

  @doc """
  Creates mock beneficial owners for testing.
  """
  def mock_beneficial_owners(count \\ 2) do
    remaining_share = 100.0

    for i <- 1..count do
      share = if i == count do
        remaining_share
      else
        max_share = remaining_share / (count - i + 1)
        share = :rand.uniform() * max_share * 1.5
        min(share, remaining_share)
      end

      remaining_share = remaining_share - share

      %{
        name: generate_czech_name(),
        share: Float.round(share, 2),
        verified: :rand.uniform() > 0.3,
        nationality: "CZ"
      }
    end
  end

  # Assertion Helpers

  @doc """
  Asserts that a risk level is valid.
  """
  def assert_valid_risk_level(level) do
    assert level in [:minimal, :low, :medium, :high, :critical],
      "Invalid risk level: #{inspect(level)}"
  end

  @doc """
  Asserts that a risk score is within valid range.
  """
  def assert_valid_risk_score(score) do
    assert is_number(score), "Risk score must be a number"
    assert score >= 0.0 and score <= 1.0,
      "Risk score must be between 0.0 and 1.0, got: #{score}"
  end

  @doc """
  Asserts that an ICO is valid format.
  """
  def assert_valid_ico(ico) do
    assert is_binary(ico), "ICO must be a string"
    assert String.match?(ico, ~r/^\d{8}$/),
      "ICO must be exactly 8 digits, got: #{ico}"
  end

  @doc """
  Asserts that compliance matches risk level.
  """
  def assert_compliance_matches_risk(compliant, risk_level) do
    expected_compliant = risk_level in [:minimal, :low, :medium]
    assert compliant == expected_compliant,
      "Compliance #{compliant} doesn't match risk level #{risk_level}"
  end

  @doc """
  Asserts that a datetime is recent (within last hour).
  """
  def assert_recent_datetime(datetime, tolerance_seconds \\ 3600) do
    assert %DateTime{} = datetime, "Expected DateTime, got: #{inspect(datetime)}"

    now = DateTime.utc_now()
    diff = DateTime.diff(now, datetime)

    assert diff >= 0 and diff <= tolerance_seconds,
      "DateTime #{datetime} is not within #{tolerance_seconds} seconds of now"
  end

  # Performance Testing Helpers

  @doc """
  Measures operation latency in milliseconds.
  """
  def measure_latency(fun) do
    start_time = System.monotonic_time(:millisecond)
    result = fun.()
    duration = System.monotonic_time(:millisecond) - start_time
    {result, duration}
  end

  @doc """
  Runs operation multiple times and returns latency statistics.
  """
  def benchmark(fun, iterations \\ 10) do
    latencies = for _i <- 1..iterations do
      {_result, duration} = measure_latency(fun)
      duration
    end

    %{
      min: Enum.min(latencies),
      max: Enum.max(latencies),
      avg: Enum.sum(latencies) / length(latencies),
      median: median(latencies),
      p95: percentile(latencies, 0.95),
      p99: percentile(latencies, 0.99)
    }
  end

  # Mock API Responses

  @doc """
  Returns mock ARES API response for testing.
  """
  def mock_ares_response(ico) do
    %{
      ico: ico,
      name: "Mock Company #{ico} s.r.o.",
      legal_form: "Společnost s ručením omezeným",
      address: %{
        street: "Testovací 123",
        city: "Praha",
        postal_code: "110 00",
        country: "CZ"
      },
      status: "Aktivní",
      founded: "2010-01-01",
      capital: 200_000
    }
  end

  @doc """
  Returns mock ISIR API response for testing.
  """
  def mock_isir_response(name) do
    %{
      found: :rand.uniform() > 0.8,
      records: if :rand.uniform() > 0.8 do
        [
          %{
            type: "insolvency",
            case_number: "INS #{:rand.uniform(9999)}/2025",
            court: "Městský soud v Praze",
            date_filed: Date.add(Date.utc_today(), -:rand.uniform(365)),
            status: "active"
          }
        ]
      else
        []
      end
    }
  end

  # Wait and Retry Helpers

  @doc """
  Waits for condition to be true with timeout.
  """
  def wait_for(condition_fun, timeout_ms \\ 5000, interval_ms \\ 100) do
    deadline = System.monotonic_time(:millisecond) + timeout_ms

    wait_loop(condition_fun, deadline, interval_ms)
  end

  defp wait_loop(condition_fun, deadline, interval_ms) do
    if condition_fun.() do
      :ok
    else
      now = System.monotonic_time(:millisecond)

      if now < deadline do
        Process.sleep(interval_ms)
        wait_loop(condition_fun, deadline, interval_ms)
      else
        {:error, :timeout}
      end
    end
  end

  @doc """
  Retries operation with exponential backoff.
  """
  def with_retry(fun, max_attempts \\ 3, initial_delay_ms \\ 100) do
    do_retry(fun, 1, max_attempts, initial_delay_ms)
  end

  defp do_retry(fun, attempt, max_attempts, delay_ms) do
    case fun.() do
      {:ok, result} ->
        {:ok, result}

      {:error, reason} when attempt < max_attempts ->
        Process.sleep(delay_ms)
        do_retry(fun, attempt + 1, max_attempts, delay_ms * 2)

      {:error, reason} ->
        {:error, {:max_retries_exceeded, reason}}
    end
  end

  # Private Helpers

  defp generate_recommendations(:minimal), do: ["Continue regular monitoring"]
  defp generate_recommendations(:low), do: ["Continue regular monitoring", "Review quarterly"]

  defp generate_recommendations(:medium) do
    [
      "Increase monitoring frequency",
      "Review risk factors monthly",
      "Consider additional due diligence"
    ]
  end

  defp generate_recommendations(:high) do
    [
      "Immediate review required",
      "Daily monitoring recommended",
      "Consider restricting access",
      "Prepare contingency plans"
    ]
  end

  defp generate_recommendations(:critical) do
    [
      "URGENT: Take immediate action",
      "Suspend operations if applicable",
      "Conduct thorough investigation",
      "Report to compliance officer",
      "Document all findings"
    ]
  end

  defp median(list) do
    sorted = Enum.sort(list)
    mid = div(length(sorted), 2)

    if rem(length(sorted), 2) == 0 do
      (Enum.at(sorted, mid - 1) + Enum.at(sorted, mid)) / 2
    else
      Enum.at(sorted, mid)
    end
  end

  defp percentile(list, p) when p >= 0 and p <= 1 do
    sorted = Enum.sort(list)
    index = round(p * (length(sorted) - 1))
    Enum.at(sorted, index)
  end
end
