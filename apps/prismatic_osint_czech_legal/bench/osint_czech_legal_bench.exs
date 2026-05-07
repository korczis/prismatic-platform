# OSINT Czech Legal Benchmarks
#
# Comprehensive benchmark suite for PrismaticOsintCzechLegal following 3NL approach.
# Run with: mix run bench/osint_czech_legal_bench.exs
#
# 3NL Layers:
# - L1 (Logic): Pure function benchmarks, risk calculations
# - L2 (Neural): Pattern matching, entity resolution
# - L3 (Linguistic): Czech text parsing, ICO/name normalization

defmodule OsintCzechLegalBench do
  @moduledoc """
  Benchee benchmark suite for PrismaticOsintCzechLegal.

  Covers:
  1. ARES lookup simulation
  2. ISIR query processing
  3. Court case parsing
  4. Commercial register queries
  5. Risk assessment calculations
  6. Entity resolution
  7. Profile building
  8. Data correlation
  9. Czech text processing
  10. Timeline construction
  """

  # ===========================================================================
  # Test Data Generators
  # ===========================================================================

  defp generate_ico do
    # Czech company ID format: 8 digits
    :rand.uniform(99_999_999)
    |> Integer.to_string()
    |> String.pad_leading(8, "0")
  end

  defp generate_ares_result(ico) do
    %{
      ico: ico,
      obchodni_firma: "ACME Czech s.r.o.",
      pravni_forma: "Spolecnost s rucenim omezenym",
      sidlo: %{
        ulice: "Vaclavske namesti",
        cislo_popisne: "1",
        obec: "Praha",
        psc: "11000",
        stat: "CZ"
      },
      datum_zapisu: ~D[2015-03-15],
      stav_subjektu: "aktivni",
      zakladni_kapital: %{
        vyse: 200_000,
        mena: "CZK"
      },
      statutarni_organ: [
        %{jmeno: "Jan", prijmeni: "Novak", funkce: "jednatel", datum_vzniku: ~D[2015-03-15]},
        %{jmeno: "Eva", prijmeni: "Svobodova", funkce: "jednatel", datum_vzniku: ~D[2018-06-01]}
      ],
      cinnosti: [
        "Vyrobu, obchod a sluzby neuvedene v prilohach 1 az 3 zivnostenskeho zakona",
        "Poradenska a konzultacni cinnost"
      ]
    }
  end

  defp generate_isir_results(count) do
    1..count
    |> Enum.map(fn i ->
      %{
        cislo_jednaci: "KSPH 40 INS #{1000 + i}/2024",
        spisova_znacka: "INS #{1000 + i}/2024",
        datum_podani: Date.add(Date.utc_today(), -:rand.uniform(365)),
        dluznik: %{
          typ: Enum.random(["fyzicka_osoba", "pravnicka_osoba"]),
          jmeno: "Dluznik #{i}",
          ico: generate_ico()
        },
        stav: Enum.random(["probíhá", "ukončeno", "aktivní"]),
        druh_insolvence: Enum.random(["konkurs", "reorganizace", "oddluzeni"]),
        soud: Enum.random(["Mestsky soud v Praze", "Krajsky soud v Brne", "Krajsky soud v Ostrave"]),
        data: %{status: Enum.random(["active", "probíhá", "aktivní", "concluded", "ukončen"])}
      }
    end)
  end

  defp generate_court_cases(count) do
    1..count
    |> Enum.map(fn i ->
      %{
        spisova_znacka: "#{:rand.uniform(99)} C #{:rand.uniform(9999)}/202#{:rand.uniform(5)}",
        soud: Enum.random([
          "Obvodní soud pro Prahu 1",
          "Mestsky soud v Praze",
          "Krajsky soud v Brne",
          "Nejvyssi soud CR"
        ]),
        druh_rizeni: Enum.random(["civilní", "trestní", "správní", "exekuční"]),
        zahajeno: Date.add(Date.utc_today(), -:rand.uniform(730)),
        stav: Enum.random(["probíhá", "ukončeno", "přerušeno"]),
        ucastnici: [
          %{role: "žalobce", jmeno: "Strana A #{i}"},
          %{role: "žalovaný", jmeno: "Strana B #{i}"}
        ],
        predmet: "Spor o zaplacení částky #{:rand.uniform(1_000_000)} CZK"
      }
    end)
  end

  defp generate_executor_records(count) do
    1..count
    |> Enum.map(fn i ->
      %{
        cislo_exekuce: "EX #{:rand.uniform(9999)}/202#{:rand.uniform(5)}",
        exekutor: %{
          jmeno: "JUDr. Exekutor #{i}",
          urad: "Exekutorsky urad v #{Enum.random(["Praze", "Brne", "Ostrave"])}"
        },
        povinny: %{
          jmeno: "Povinny #{i}",
          ico: generate_ico()
        },
        opravneny: "Opravneny #{i}",
        castka: :rand.uniform(500_000),
        mena: "CZK",
        stav: Enum.random(["probíhá", "ukončeno", "aktivní"]),
        data: %{status: Enum.random(["active", "probíhá", "aktivní", "concluded", "ukončen"])}
      }
    end)
  end

  defp generate_company_profile do
    ico = generate_ico()
    %{
      ico: ico,
      commercial_register: %{
        data: generate_ares_result(ico),
        status: "active"
      },
      isir: generate_isir_results(:rand.uniform(3)),
      court_cases: generate_court_cases(:rand.uniform(5)),
      executors: generate_executor_records(:rand.uniform(2))
    }
  end

  defp generate_person_records(count) do
    1..count
    |> Enum.map(fn i ->
      source = Enum.random([:court_cases, :isir, :executors])
      name = "Jan Novak #{i}"

      case source do
        :court_cases ->
          {source, %{name: name, role: "žalovaný", data: %{role: "defendant"}}}
        :isir ->
          {source, %{debtor_name: name, data: %{debtor_name: name, role: "debtor"}}}
        :executors ->
          {source, %{name: name, data: %{role: "povinny"}}}
      end
    end)
    |> Enum.group_by(fn {source, _} -> source end, fn {_, data} -> data end)
    |> Map.new()
  end

  # ===========================================================================
  # Suite 1: ARES Lookup Benchmarks
  # ===========================================================================

  def run_ares_lookup_benchmarks do
    IO.puts("\n=== Suite 1: ARES Lookup Benchmarks ===\n")

    single_ico = generate_ico()
    batch_icos = 1..100 |> Enum.map(fn _ -> generate_ico() end)
    ares_result = generate_ares_result(single_ico)

    Benchee.run(
      %{
        "prismatic_osint_czech_legal/ARES.validate/ico" => fn ->
          ico = single_ico
          String.length(ico) == 8 and Regex.match?(~r/^\d+$/, ico)
        end,

        "prismatic_osint_czech_legal/ARES.calculate/ico_checksum" => fn ->
          # Czech ICO uses weighted checksum
          ico = single_ico
          weights = [8, 7, 6, 5, 4, 3, 2, 1]

          ico
          |> String.graphemes()
          |> Enum.map(&String.to_integer/1)
          |> Enum.zip(weights)
          |> Enum.map(fn {digit, weight} -> digit * weight end)
          |> Enum.sum()
          |> rem(11)
          |> Kernel.==(0)
        end,

        "prismatic_osint_czech_legal/ARES.validate/ico_batch" => fn ->
          Enum.map(batch_icos, fn ico ->
            String.length(ico) == 8 and Regex.match?(~r/^\d+$/, ico)
          end)
        end,

        "prismatic_osint_czech_legal/ARES.parse/result" => fn ->
          %{
            ico: ares_result.ico,
            name: ares_result.obchodni_firma,
            legal_form: ares_result.pravni_forma,
            status: ares_result.stav_subjektu,
            registered: ares_result.datum_zapisu,
            capital: get_in(ares_result, [:zakladni_kapital, :vyse])
          }
        end,

        "prismatic_osint_czech_legal/ARES.extract/company_address" => fn ->
          sidlo = ares_result.sidlo
          "#{sidlo.ulice} #{sidlo.cislo_popisne}, #{sidlo.psc} #{sidlo.obec}"
        end,

        "prismatic_osint_czech_legal/ARES.extract/statutory_organ" => fn ->
          ares_result.statutarni_organ
          |> Enum.map(fn person ->
            "#{person.jmeno} #{person.prijmeni} (#{person.funkce})"
          end)
        end,

        "prismatic_osint_czech_legal/ARES.parse/business_activities" => fn ->
          ares_result.cinnosti
          |> Enum.map(&String.trim/1)
          |> Enum.with_index()
          |> Enum.map(fn {activity, i} -> {i + 1, activity} end)
        end,

        "prismatic_osint_czech_legal/ARES.check/company_status" => fn ->
          status = ares_result.stav_subjektu
          cond do
            status in ["aktivni", "active"] -> :active
            status in ["v likvidaci", "in_liquidation"] -> :liquidation
            status in ["zaniklý", "dissolved"] -> :dissolved
            true -> :unknown
          end
        end
      },
      warmup: 1,
      time: 3,
      memory_time: 1,
      formatters: [Benchee.Formatters.Console]
    )
  end

  # ===========================================================================
  # Suite 2: ISIR Query Benchmarks
  # ===========================================================================

  def run_isir_query_benchmarks do
    IO.puts("\n=== Suite 2: ISIR Query Benchmarks ===\n")

    small_isir = generate_isir_results(5)
    large_isir = generate_isir_results(100)

    Benchee.run(
      %{
        "prismatic_osint_czech_legal/ISIR.parse/case_number" => fn ->
          case_num = "KSPH 40 INS 1234/2024"
          Regex.named_captures(
            ~r/(?<soud>[A-Z]+)\s+(?<senat>\d+)\s+INS\s+(?<cislo>\d+)\/(?<rok>\d+)/,
            case_num
          )
        end,

        "prismatic_osint_czech_legal/ISIR.filter/active_insolvencies" => fn ->
          Enum.filter(large_isir, fn record ->
            status = get_in(record, [:data, :status])
            status in ["active", "probíhá", "aktivní"]
          end)
        end,

        "prismatic_osint_czech_legal/ISIR.filter/by_insolvency_type" => fn ->
          Enum.group_by(large_isir, & &1.druh_insolvence)
        end,

        "prismatic_osint_czech_legal/ISIR.extract/debtor_info" => fn ->
          Enum.map(large_isir, fn record ->
            %{
              name: record.dluznik.jmeno,
              ico: record.dluznik.ico,
              type: record.dluznik.typ
            }
          end)
        end,

        "prismatic_osint_czech_legal/ISIR.sort/by_filing_date" => fn ->
          Enum.sort_by(large_isir, & &1.datum_podani, Date)
        end,

        "prismatic_osint_czech_legal/ISIR.group/by_court" => fn ->
          Enum.group_by(large_isir, & &1.soud)
        end,

        "prismatic_osint_czech_legal/ISIR.calculate/insolvency_duration" => fn ->
          Enum.map(large_isir, fn record ->
            Date.diff(Date.utc_today(), record.datum_podani)
          end)
        end,

        "prismatic_osint_czech_legal/ISIR.aggregate/stats" => fn ->
          large_isir
          |> Enum.reduce(%{total: 0, active: 0, concluded: 0}, fn record, acc ->
            status = get_in(record, [:data, :status])
            %{
              total: acc.total + 1,
              active: acc.active + if(status in ["active", "probíhá", "aktivní"], do: 1, else: 0),
              concluded: acc.concluded + if(status in ["concluded", "ukončen", "ukončeno"], do: 1, else: 0)
            }
          end)
        end
      },
      warmup: 1,
      time: 3,
      memory_time: 1,
      formatters: [Benchee.Formatters.Console]
    )
  end

  # ===========================================================================
  # Suite 3: Court Case Parsing Benchmarks
  # ===========================================================================

  def run_court_case_benchmarks do
    IO.puts("\n=== Suite 3: Court Case Parsing Benchmarks ===\n")

    small_cases = generate_court_cases(10)
    large_cases = generate_court_cases(200)

    Benchee.run(
      %{
        "prismatic_osint_czech_legal/CourtCases.parse/case_reference" => fn ->
          ref = "12 C 1234/2024"
          Regex.named_captures(
            ~r/(?<senat>\d+)\s+(?<typ>[A-Z]+)\s+(?<cislo>\d+)\/(?<rok>\d+)/,
            ref
          )
        end,

        "prismatic_osint_czech_legal/CourtCases.extract/parties" => fn ->
          Enum.flat_map(small_cases, fn case_record ->
            Enum.map(case_record.ucastnici, fn party ->
              %{case: case_record.spisova_znacka, role: party.role, name: party.jmeno}
            end)
          end)
        end,

        "prismatic_osint_czech_legal/CourtCases.filter/by_case_type" => fn ->
          Enum.group_by(large_cases, & &1.druh_rizeni)
        end,

        "prismatic_osint_czech_legal/CourtCases.filter/active_cases" => fn ->
          Enum.filter(large_cases, & &1.stav == "probíhá")
        end,

        "prismatic_osint_czech_legal/CourtCases.sort/by_start_date" => fn ->
          Enum.sort_by(large_cases, & &1.zahajeno, Date)
        end,

        "prismatic_osint_czech_legal/CourtCases.group/by_court" => fn ->
          Enum.group_by(large_cases, & &1.soud)
        end,

        "prismatic_osint_czech_legal/CourtCases.calculate/case_duration" => fn ->
          Enum.map(large_cases, fn case_record ->
            Date.diff(Date.utc_today(), case_record.zahajeno)
          end)
        end,

        "prismatic_osint_czech_legal/CourtCases.parse/subject_amount" => fn ->
          Enum.map(small_cases, fn case_record ->
            case Regex.run(~r/(\d+(?:\s\d+)*)\s*CZK/, case_record.predmet) do
              [_, amount] ->
                amount
                |> String.replace(" ", "")
                |> String.to_integer()
              _ -> nil
            end
          end)
        end,

        "prismatic_osint_czech_legal/CourtCases.aggregate/court_stats" => fn ->
          large_cases
          |> Enum.group_by(& &1.soud)
          |> Enum.map(fn {court, cases} ->
            {court, %{
              total: length(cases),
              active: Enum.count(cases, & &1.stav == "probíhá"),
              civil: Enum.count(cases, & &1.druh_rizeni == "civilní"),
              criminal: Enum.count(cases, & &1.druh_rizeni == "trestní")
            }}
          end)
          |> Map.new()
        end
      },
      warmup: 1,
      time: 3,
      memory_time: 1,
      formatters: [Benchee.Formatters.Console]
    )
  end

  # ===========================================================================
  # Suite 4: Commercial Register Benchmarks
  # ===========================================================================

  def run_commercial_register_benchmarks do
    IO.puts("\n=== Suite 4: Commercial Register Benchmarks ===\n")

    companies = 1..50 |> Enum.map(fn _ ->
      ico = generate_ico()
      generate_ares_result(ico)
    end)

    Benchee.run(
      %{
        "prismatic_osint_czech_legal/CommercialRegister.search/by_name" => fn ->
          query = "ACME"
          Enum.filter(companies, fn company ->
            String.contains?(String.downcase(company.obchodni_firma), String.downcase(query))
          end)
        end,

        "prismatic_osint_czech_legal/CommercialRegister.search/by_ico" => fn ->
          target_ico = List.first(companies).ico
          Enum.find(companies, & &1.ico == target_ico)
        end,

        "prismatic_osint_czech_legal/CommercialRegister.filter/by_legal_form" => fn ->
          Enum.group_by(companies, & &1.pravni_forma)
        end,

        "prismatic_osint_czech_legal/CommercialRegister.filter/by_location" => fn ->
          Enum.filter(companies, fn company ->
            company.sidlo.obec == "Praha"
          end)
        end,

        "prismatic_osint_czech_legal/CommercialRegister.extract/capital_info" => fn ->
          Enum.map(companies, fn company ->
            %{
              ico: company.ico,
              capital: company.zakladni_kapital.vyse,
              currency: company.zakladni_kapital.mena
            }
          end)
        end,

        "prismatic_osint_czech_legal/CommercialRegister.calculate/company_age" => fn ->
          Enum.map(companies, fn company ->
            Date.diff(Date.utc_today(), company.datum_zapisu) |> div(365)
          end)
        end,

        "prismatic_osint_czech_legal/CommercialRegister.count/executives" => fn ->
          Enum.map(companies, fn company ->
            {company.ico, length(company.statutarni_organ)}
          end)
        end,

        "prismatic_osint_czech_legal/CommercialRegister.aggregate/by_city" => fn ->
          companies
          |> Enum.group_by(fn company -> company.sidlo.obec end)
          |> Enum.map(fn {city, city_companies} ->
            {city, %{
              count: length(city_companies),
              total_capital: Enum.sum(Enum.map(city_companies, fn c -> c.zakladni_kapital.vyse end))
            }}
          end)
          |> Map.new()
        end
      },
      warmup: 1,
      time: 3,
      memory_time: 1,
      formatters: [Benchee.Formatters.Console]
    )
  end

  # ===========================================================================
  # Suite 5: Risk Assessment Benchmarks
  # ===========================================================================

  def run_risk_assessment_benchmarks do
    IO.puts("\n=== Suite 5: Risk Assessment Benchmarks ===\n")

    low_risk_profile = %{
      isir: [],
      court_cases: [],
      executors: [],
      commercial_register: %{status: "active", data: %{status: "active"}}
    }

    medium_risk_profile = %{
      isir: generate_isir_results(1) |> Enum.map(fn r -> Map.put(r, :data, %{status: "concluded"}) end),
      court_cases: generate_court_cases(3),
      executors: [],
      commercial_register: %{status: "active", data: %{status: "active"}}
    }

    high_risk_profile = %{
      isir: generate_isir_results(2) |> Enum.map(fn r -> Map.put(r, :data, %{status: "active"}) end),
      court_cases: generate_court_cases(6),
      executors: generate_executor_records(2) |> Enum.map(fn r -> Map.put(r, :data, %{status: "active"}) end),
      commercial_register: %{status: "inactive", data: %{status: "inactive"}}
    }

    batch_profiles = 1..100 |> Enum.map(fn _ -> generate_company_profile() end)

    Benchee.run(
      %{
        "prismatic_osint_czech_legal/RiskAssessment.calculate/low_risk" => fn ->
          PrismaticOsintCzechLegal.RiskAssessment.calculate(low_risk_profile)
        end,

        "prismatic_osint_czech_legal/RiskAssessment.calculate/medium_risk" => fn ->
          PrismaticOsintCzechLegal.RiskAssessment.calculate(medium_risk_profile)
        end,

        "prismatic_osint_czech_legal/RiskAssessment.calculate/high_risk" => fn ->
          PrismaticOsintCzechLegal.RiskAssessment.calculate(high_risk_profile)
        end,

        "prismatic_osint_czech_legal/RiskAssessment.calculate/batch" => fn ->
          Enum.map(batch_profiles, &PrismaticOsintCzechLegal.RiskAssessment.calculate/1)
        end,

        "prismatic_osint_czech_legal/RiskAssessment.calculate/insolvency_risk" => fn ->
          isir_data = generate_isir_results(5)
          has_active = Enum.any?(isir_data, fn r ->
            status = get_in(r, [:data, :status])
            status in ["active", "probíhá", "aktivní"]
          end)
          if has_active, do: 0.4, else: 0.0
        end,

        "prismatic_osint_czech_legal/RiskAssessment.calculate/court_risk" => fn ->
          court_data = generate_court_cases(10)
          count = length(court_data)
          cond do
            count >= 5 -> 0.2
            count >= 3 -> 0.15
            count >= 1 -> 0.1
            true -> 0.0
          end
        end,

        "prismatic_osint_czech_legal/RiskAssessment.aggregate/factors" => fn ->
          factors = [
            {:insolvency, 0.2},
            {:court_cases, 0.15},
            {:executions, 0.0},
            {:status, 0.0}
          ]

          total = factors |> Enum.map(&elem(&1, 1)) |> Enum.sum() |> min(1.0)

          level = cond do
            total >= 0.7 -> :critical
            total >= 0.5 -> :high
            total >= 0.3 -> :medium
            total >= 0.1 -> :low
            true -> :minimal
          end

          %{score: total, level: level, factors: factors}
        end,

        "prismatic_osint_czech_legal/RiskAssessment.rank/profiles_by_risk" => fn ->
          batch_profiles
          |> Enum.map(fn profile ->
            {:ok, risk} = PrismaticOsintCzechLegal.RiskAssessment.calculate(profile)
            {profile.ico, risk.score}
          end)
          |> Enum.sort_by(fn {_, score} -> -score end)
        end
      },
      warmup: 1,
      time: 3,
      memory_time: 1,
      formatters: [Benchee.Formatters.Console]
    )
  end

  # ===========================================================================
  # Suite 6: Entity Resolution Benchmarks
  # ===========================================================================

  def run_entity_resolution_benchmarks do
    IO.puts("\n=== Suite 6: Entity Resolution Benchmarks ===\n")

    small_records = generate_person_records(20)
    large_records = generate_person_records(200)

    Benchee.run(
      %{
        "prismatic_osint_czech_legal/EntityResolver.resolve/small_dataset" => fn ->
          PrismaticOsintCzechLegal.EntityResolver.resolve_person_entities(small_records)
        end,

        "prismatic_osint_czech_legal/EntityResolver.resolve/large_dataset" => fn ->
          PrismaticOsintCzechLegal.EntityResolver.resolve_person_entities(large_records)
        end,

        "prismatic_osint_czech_legal/EntityResolver.normalize/czech_name" => fn ->
          names = ["Jan Novák", "JAN NOVÁK", "  jan   novák  ", "Jan  Novák"]
          Enum.map(names, fn name ->
            name
            |> String.downcase()
            |> String.trim()
            |> String.replace(~r/\s+/, " ")
          end)
        end,

        "prismatic_osint_czech_legal/EntityResolver.extract/name_from_records" => fn ->
          records = large_records
          |> Enum.flat_map(fn {source, data} ->
            records = if is_list(data), do: data, else: [data]
            Enum.map(records, &{source, &1})
          end)

          Enum.map(records, fn {_source, record} ->
            Map.get(record, :name) || Map.get(record, :debtor_name) ||
              get_in(record.data || %{}, [:debtor_name])
          end)
        end,

        "prismatic_osint_czech_legal/EntityResolver.group/by_normalized_name" => fn ->
          records = large_records
          |> Enum.flat_map(fn {source, data} ->
            records = if is_list(data), do: data, else: [data]
            Enum.map(records, &{source, &1})
          end)

          Enum.group_by(records, fn {_source, record} ->
            name = Map.get(record, :name) || Map.get(record, :debtor_name) || ""
            name |> String.downcase() |> String.trim() |> String.replace(~r/\s+/, " ")
          end)
        end,

        "prismatic_osint_czech_legal/EntityResolver.calculate/entity_confidence" => fn ->
          source_counts = 1..100 |> Enum.map(fn _ -> :rand.uniform(4) end)
          Enum.map(source_counts, fn count ->
            (count / 4 * 0.8 + 0.2) |> Float.round(2) |> min(1.0)
          end)
        end,

        "prismatic_osint_czech_legal/EntityResolver.deduplicate/entities" => fn ->
          entities = 1..100 |> Enum.map(fn i ->
            %{name: "Jan Novak #{rem(i, 10)}", ico: generate_ico()}
          end)

          Enum.uniq_by(entities, & &1.name)
        end,

        "prismatic_osint_czech_legal/EntityResolver.merge/entity_records" => fn ->
          grouped = [
            {:court_cases, [%{role: "defendant"}]},
            {:isir, [%{role: "debtor"}]},
            {:executors, [%{role: "povinny"}]}
          ]

          roles = Enum.flat_map(grouped, fn {_source, records} ->
            Enum.map(records, fn r -> r.role end)
          end)
          |> Enum.frequencies()
          |> Enum.max_by(fn {_, count} -> count end, fn -> {"unknown", 0} end)
          |> elem(0)

          %{merged_role: roles}
        end
      },
      warmup: 1,
      time: 3,
      memory_time: 1,
      formatters: [Benchee.Formatters.Console]
    )
  end

  # ===========================================================================
  # Suite 7: Profile Building Benchmarks
  # ===========================================================================

  def run_profile_building_benchmarks do
    IO.puts("\n=== Suite 7: Profile Building Benchmarks ===\n")

    single_profile_data = %{
      commercial_register: generate_ares_result(generate_ico()),
      isir: generate_isir_results(3),
      court_cases: generate_court_cases(5),
      executors: generate_executor_records(2)
    }

    batch_profiles = 1..50 |> Enum.map(fn _ -> generate_company_profile() end)

    Benchee.run(
      %{
        "prismatic_osint_czech_legal/ProfileBuilder.build/basic" => fn ->
          data = single_profile_data
          %{
            ico: data.commercial_register.ico,
            name: data.commercial_register.obchodni_firma,
            status: data.commercial_register.stav_subjektu
          }
        end,

        "prismatic_osint_czech_legal/ProfileBuilder.build/comprehensive" => fn ->
          data = single_profile_data
          {:ok, risk} = PrismaticOsintCzechLegal.RiskAssessment.calculate(%{
            isir: data.isir,
            court_cases: data.court_cases,
            executors: data.executors,
            commercial_register: %{data: data.commercial_register, status: data.commercial_register.stav_subjektu}
          })

          %{
            basic_info: %{
              ico: data.commercial_register.ico,
              name: data.commercial_register.obchodni_firma,
              legal_form: data.commercial_register.pravni_forma,
              registered: data.commercial_register.datum_zapisu
            },
            legal_proceedings: %{
              insolvency: data.isir,
              court_cases: data.court_cases,
              executions: data.executors
            },
            risk_assessment: risk
          }
        end,

        "prismatic_osint_czech_legal/ProfileBuilder.build/batch" => fn ->
          Enum.map(batch_profiles, fn profile ->
            %{
              ico: profile.ico,
              source_count: 4,
              has_issues: not Enum.empty?(profile.isir) or not Enum.empty?(profile.executors)
            }
          end)
        end,

        "prismatic_osint_czech_legal/ProfileBuilder.aggregate/source_counts" => fn ->
          Enum.map(batch_profiles, fn profile ->
            %{
              ico: profile.ico,
              isir_count: length(profile.isir),
              court_count: length(profile.court_cases),
              executor_count: length(profile.executors)
            }
          end)
        end,

        "prismatic_osint_czech_legal/ProfileBuilder.extract/all_executives" => fn ->
          Enum.flat_map(batch_profiles, fn profile ->
            case profile.commercial_register do
              %{data: %{statutarni_organ: organ}} when is_list(organ) ->
                Enum.map(organ, fn exec ->
                  %{
                    ico: profile.ico,
                    name: "#{exec.jmeno} #{exec.prijmeni}",
                    role: exec.funkce
                  }
                end)
              _ -> []
            end
          end)
        end,

        "prismatic_osint_czech_legal/ProfileBuilder.identify/problem_companies" => fn ->
          Enum.filter(batch_profiles, fn profile ->
            has_active_isir = Enum.any?(profile.isir, fn r ->
              get_in(r, [:data, :status]) in ["active", "probíhá", "aktivní"]
            end)
            has_active_exec = Enum.any?(profile.executors, fn r ->
              get_in(r, [:data, :status]) in ["active", "probíhá", "aktivní"]
            end)
            has_active_isir or has_active_exec
          end)
        end,

        "prismatic_osint_czech_legal/ProfileBuilder.calculate/completeness_score" => fn ->
          Enum.map(batch_profiles, fn profile ->
            scores = [
              if(profile.commercial_register != nil, do: 1, else: 0),
              if(length(profile.isir) >= 0, do: 1, else: 0),
              if(length(profile.court_cases) >= 0, do: 1, else: 0),
              if(length(profile.executors) >= 0, do: 1, else: 0)
            ]
            {profile.ico, Enum.sum(scores) / 4}
          end)
        end
      },
      warmup: 1,
      time: 3,
      memory_time: 1,
      formatters: [Benchee.Formatters.Console]
    )
  end

  # ===========================================================================
  # Suite 8: Data Correlation Benchmarks
  # ===========================================================================

  def run_correlation_benchmarks do
    IO.puts("\n=== Suite 8: Data Correlation Benchmarks ===\n")

    source_data = %{
      commercial_register: generate_ares_result(generate_ico()),
      isir: generate_isir_results(5),
      court_cases: generate_court_cases(10),
      executors: generate_executor_records(3)
    }

    multi_company_data = 1..20 |> Enum.map(fn _ ->
      ico = generate_ico()
      {ico, %{
        commercial_register: generate_ares_result(ico),
        isir: generate_isir_results(:rand.uniform(3)),
        court_cases: generate_court_cases(:rand.uniform(5)),
        executors: generate_executor_records(:rand.uniform(2))
      }}
    end) |> Map.new()

    Benchee.run(
      %{
        "prismatic_osint_czech_legal/Correlation.correlate/by_ico" => fn ->
          ico = source_data.commercial_register.ico
          %{
            commercial_register: source_data.commercial_register.ico == ico,
            isir: Enum.filter(source_data.isir, & &1.dluznik.ico == ico),
            executors: Enum.filter(source_data.executors, & &1.povinny.ico == ico)
          }
        end,

        "prismatic_osint_czech_legal/Correlation.cross_reference/names" => fn ->
          company_name = source_data.commercial_register.obchodni_firma
          normalized = String.downcase(company_name)

          %{
            court_matches: Enum.filter(source_data.court_cases, fn c ->
              Enum.any?(c.ucastnici, fn party ->
                String.contains?(String.downcase(party.jmeno), normalized)
              end)
            end)
          }
        end,

        "prismatic_osint_czech_legal/Correlation.correlate/all_sources" => fn ->
          ico = source_data.commercial_register.ico

          results = %{
            commercial_register: source_data.commercial_register,
            isir: source_data.isir,
            court_cases: source_data.court_cases,
            executors: source_data.executors
          }

          successful = results
          |> Enum.filter(fn {_, data} ->
            case data do
              list when is_list(list) -> length(list) > 0
              map when is_map(map) -> map_size(map) > 0
              _ -> false
            end
          end)
          |> Map.new()

          %{ico: ico, correlated_sources: map_size(successful)}
        end,

        "prismatic_osint_czech_legal/Correlation.find/related_companies" => fn ->
          # Find companies with shared executives
          all_executives = multi_company_data
          |> Enum.flat_map(fn {ico, data} ->
            case data.commercial_register do
              %{statutarni_organ: organ} when is_list(organ) ->
                Enum.map(organ, fn exec ->
                  {"#{exec.jmeno} #{exec.prijmeni}", ico}
                end)
              _ -> []
            end
          end)

          all_executives
          |> Enum.group_by(fn {name, _} -> name end, fn {_, ico} -> ico end)
          |> Enum.filter(fn {_, icos} -> length(Enum.uniq(icos)) > 1 end)
        end,

        "prismatic_osint_czech_legal/Correlation.calculate/strength" => fn ->
          sources_found = 3  # out of 4
          data_completeness = 0.85
          consistency_score = 0.90

          (sources_found / 4 * 0.4) +
          (data_completeness * 0.3) +
          (consistency_score * 0.3)
        end,

        "prismatic_osint_czech_legal/Correlation.correlate/temporal" => fn ->
          # Find overlapping time periods
          isir_dates = Enum.map(source_data.isir, & &1.datum_podani)
          court_dates = Enum.map(source_data.court_cases, & &1.zahajeno)

          all_dates = isir_dates ++ court_dates
          if length(all_dates) > 1 do
            sorted = Enum.sort(all_dates, Date)
            earliest = List.first(sorted)
            latest = List.last(sorted)
            Date.diff(latest, earliest)
          else
            0
          end
        end
      },
      warmup: 1,
      time: 3,
      memory_time: 1,
      formatters: [Benchee.Formatters.Console]
    )
  end

  # ===========================================================================
  # Suite 9: Czech Text Processing Benchmarks
  # ===========================================================================

  def run_czech_text_benchmarks do
    IO.puts("\n=== Suite 9: Czech Text Processing Benchmarks ===\n")

    czech_names = [
      "Jan Novák",
      "Marie Svobodová",
      "Jiří Dvořák",
      "Lucie Černá",
      "Petr REDACTED",
      "Kateřina Veselá",
      "Tomáš Kučera",
      "Anna Marková"
    ]

    czech_addresses = [
      "Václavské náměstí 1, 110 00 Praha 1",
      "Masarykova třída 123/45, 602 00 Brno",
      "28. října 1234/56, 702 00 Ostrava",
      "Karlova 12, 400 01 Ústí nad Labem"
    ]

    czech_company_names = [
      "ACME Technologie s.r.o.",
      "České dráhy, a.s.",
      "ŠKODA AUTO a.s.",
      "Komerční banka, a.s.",
      "Česká pošta, s.p."
    ]

    Benchee.run(
      %{
        "prismatic_osint_czech_legal/CzechText.normalize/remove_diacritics" => fn ->
          Enum.map(czech_names, fn name ->
            name
            |> String.normalize(:nfd)
            |> String.replace(~r/[^\x00-\x7F]/u, "")
          end)
        end,

        "prismatic_osint_czech_legal/CzechText.normalize/preserve_diacritics" => fn ->
          Enum.map(czech_names, fn name ->
            name |> String.downcase() |> String.trim()
          end)
        end,

        "prismatic_osint_czech_legal/CzechText.parse/address" => fn ->
          Enum.map(czech_addresses, fn addr ->
            case Regex.named_captures(
              ~r/(?<street>.+?)\s+(?<number>\d+[\/\d]*),\s*(?<psc>\d{3}\s?\d{2})\s+(?<city>.+)/,
              addr
            ) do
              nil -> %{raw: addr}
              captures -> captures
            end
          end)
        end,

        "prismatic_osint_czech_legal/CzechText.extract/postal_code" => fn ->
          Enum.map(czech_addresses, fn addr ->
            case Regex.run(~r/\d{3}\s?\d{2}/, addr) do
              [psc] -> String.replace(psc, " ", "")
              _ -> nil
            end
          end)
        end,

        "prismatic_osint_czech_legal/CzechText.identify/company_type" => fn ->
          Enum.map(czech_company_names, fn name ->
            cond do
              String.contains?(name, "s.r.o.") -> :sro
              String.contains?(name, "a.s.") -> :as
              String.contains?(name, "s.p.") -> :sp
              String.contains?(name, "v.o.s.") -> :vos
              String.contains?(name, "k.s.") -> :ks
              true -> :other
            end
          end)
        end,

        "prismatic_osint_czech_legal/CzechText.extract/company_type_suffix" => fn ->
          Enum.map(czech_company_names, fn name ->
            case Regex.run(~r/(s\.r\.o\.|a\.s\.|s\.p\.|v\.o\.s\.|k\.s\.)/, name) do
              [_, suffix] -> suffix
              _ -> nil
            end
          end)
        end,

        "prismatic_osint_czech_legal/CzechText.tokenize/text" => fn ->
          text = "Společnost ACME s.r.o. se sídlem v Praze, IČO: 12345678, byla založena v roce 2015."
          String.split(text, ~r/[\s,.:]+/, trim: true)
        end,

        "prismatic_osint_czech_legal/CzechText.extract/dates" => fn ->
          texts = [
            "Založeno: 15. března 2015",
            "Datum zápisu: 1.1.2020",
            "Změna: 23. 12. 2024"
          ]
          Enum.map(texts, fn text ->
            Regex.run(~r/(\d{1,2})\.\s*(\d{1,2})\.\s*(\d{4})/, text)
          end)
        end,

        "prismatic_osint_czech_legal/CzechText.parse/amount" => fn ->
          amounts = [
            "200 000 Kč",
            "1.500.000,50 CZK",
            "50000 korun",
            "2,5 mil. Kč"
          ]
          Enum.map(amounts, fn amount ->
            cleaned = amount
            |> String.replace(~r/\s/, "")
            |> String.replace(".", "")
            |> String.replace(",", ".")
            case Regex.run(~r/[\d.]+/, cleaned) do
              [num] -> Float.parse(num)
              _ -> nil
            end
          end)
        end
      },
      warmup: 1,
      time: 3,
      memory_time: 1,
      formatters: [Benchee.Formatters.Console]
    )
  end

  # ===========================================================================
  # Suite 10: Timeline Construction Benchmarks
  # ===========================================================================

  def run_timeline_benchmarks do
    IO.puts("\n=== Suite 10: Timeline Construction Benchmarks ===\n")

    profile = generate_company_profile()

    events_data = %{
      isir: Enum.map(profile.isir, fn r ->
        %{type: :insolvency, date: r.datum_podani, description: r.cislo_jednaci}
      end),
      court_cases: Enum.map(profile.court_cases, fn r ->
        %{type: :court_case, date: r.zahajeno, description: r.spisova_znacka}
      end),
      registration: [
        %{type: :registration, date: profile.commercial_register.data.datum_zapisu, description: "Company registered"}
      ]
    }

    Benchee.run(
      %{
        "prismatic_osint_czech_legal/Timeline.build/basic" => fn ->
          events_data
          |> Enum.flat_map(fn {_source, events} -> events end)
          |> Enum.sort_by(& &1.date, Date)
        end,

        "prismatic_osint_czech_legal/Timeline.build/reverse" => fn ->
          events_data
          |> Enum.flat_map(fn {_source, events} -> events end)
          |> Enum.sort_by(& &1.date, {:desc, Date})
        end,

        "prismatic_osint_czech_legal/Timeline.filter/recent_events" => fn ->
          cutoff = Date.add(Date.utc_today(), -365)
          events_data
          |> Enum.flat_map(fn {_source, events} -> events end)
          |> Enum.filter(fn event ->
            Date.compare(event.date, cutoff) == :gt
          end)
        end,

        "prismatic_osint_czech_legal/Timeline.group/by_year" => fn ->
          events_data
          |> Enum.flat_map(fn {_source, events} -> events end)
          |> Enum.group_by(fn event -> event.date.year end)
        end,

        "prismatic_osint_czech_legal/Timeline.group/by_type" => fn ->
          events_data
          |> Enum.flat_map(fn {_source, events} -> events end)
          |> Enum.group_by(& &1.type)
        end,

        "prismatic_osint_czech_legal/Timeline.calculate/event_frequency" => fn ->
          all_events = Enum.flat_map(events_data, fn {_, events} -> events end)
          dates = Enum.map(all_events, & &1.date)

          if length(dates) > 1 do
            sorted = Enum.sort(dates, Date)
            first = List.first(sorted)
            last = List.last(sorted)
            days = Date.diff(last, first)
            if days > 0, do: length(all_events) / days, else: 0
          else
            0
          end
        end,

        "prismatic_osint_czech_legal/Timeline.identify/event_clusters" => fn ->
          all_events = events_data
          |> Enum.flat_map(fn {_source, events} -> events end)
          |> Enum.sort_by(& &1.date, Date)

          # Find events within 30 days of each other
          all_events
          |> Enum.chunk_every(2, 1, :discard)
          |> Enum.filter(fn [e1, e2] ->
            Date.diff(e2.date, e1.date) <= 30
          end)
        end,

        "prismatic_osint_czech_legal/Timeline.annotate/events" => fn ->
          events_data
          |> Enum.flat_map(fn {source, events} ->
            Enum.map(events, fn event ->
              Map.merge(event, %{
                source: source,
                days_ago: Date.diff(Date.utc_today(), event.date),
                severity: case event.type do
                  :insolvency -> :high
                  :court_case -> :medium
                  _ -> :low
                end
              })
            end)
          end)
          |> Enum.sort_by(& &1.date, {:desc, Date})
        end
      },
      warmup: 1,
      time: 3,
      memory_time: 1,
      formatters: [Benchee.Formatters.Console]
    )
  end

  # ===========================================================================
  # Main Entry Point
  # ===========================================================================

  def run_all do
    IO.puts("""

    ============================================================
    PRISMATIC OSINT CZECH LEGAL - COMPREHENSIVE BENCHMARK SUITE
    3NL Approach: Logic | Neural | Linguistic
    ============================================================
    """)

    run_ares_lookup_benchmarks()
    run_isir_query_benchmarks()
    run_court_case_benchmarks()
    run_commercial_register_benchmarks()
    run_risk_assessment_benchmarks()
    run_entity_resolution_benchmarks()
    run_profile_building_benchmarks()
    run_correlation_benchmarks()
    run_czech_text_benchmarks()
    run_timeline_benchmarks()

    IO.puts("""

    ============================================================
    BENCHMARK COMPLETE
    ============================================================
    """)
  end
end

# Run all benchmarks
OsintCzechLegalBench.run_all()
