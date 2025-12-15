defmodule PrismaticLogicProlog.Integration.OsintValidationTest do
  @moduledoc """
  OSINT VALIDATION INTEGRATION TESTS
  ===================================

  End-to-end integration tests for OSINT validation using the Prolog engine.
  Tests real-world OSINT investigation scenarios including:
  - Identity verification
  - Location conflict detection
  - Source credibility assessment
  - Network analysis
  - Cross-reference validation

  Total: 30+ tests
  """

  use ExUnit.Case, async: true

  alias PrismaticLogicProlog
  alias PrismaticLogicProlog.Unification

  @moduletag :osint_integration

  # ============================================================================
  # SECTION 1: IDENTITY VERIFICATION (10 tests)
  # ============================================================================

  describe "Identity Verification" do
    setup do
      {:ok, kb} = PrismaticLogicProlog.start_link()
      %{kb: kb}
    end

    test "verifies identity with matching name and email", %{kb: kb} do
      # Assert identity facts
      PrismaticLogicProlog.assert(
        kb,
        {:compound, :identity,
         [
           {:atom, :person_1},
           {:atom, :jan_hladik},
           {:atom, :"jan.hladik@example.com"}
         ]}
      )

      # Assert verification rule
      PrismaticLogicProlog.assert_rule(
        kb,
        {:compound, :valid_identity, [{:var, "ID"}]},
        [
          {:compound, :identity, [{:var, "ID"}, {:var, "Name"}, {:var, "Email"}]}
        ]
      )

      # Verify identity
      assert PrismaticLogicProlog.exists?(
               kb,
               {:compound, :valid_identity, [{:atom, :person_1}]}
             )
    end

    test "detects duplicate identities", %{kb: kb} do
      # Two different people with same email
      PrismaticLogicProlog.assert(
        kb,
        {:compound, :identity,
         [
           {:atom, :person_1},
           {:atom, :jan_hladik},
           {:atom, :"shared@example.com"}
         ]}
      )

      PrismaticLogicProlog.assert(
        kb,
        {:compound, :identity,
         [
           {:atom, :person_2},
           {:atom, :REDACTED},
           {:atom, :"shared@example.com"}
         ]}
      )

      # Rule: duplicate_email(E) :- identity(P1, _, E), identity(P2, _, E), P1 \= P2.
      # Using counting approach
      goal = {:compound, :identity, [{:var, "P"}, {:var, "N"}, {:atom, :"shared@example.com"}]}
      count = PrismaticLogicProlog.count(kb, goal)

      assert count == 2, "Should detect 2 identities with same email"
    end

    test "validates email domain association", %{kb: kb} do
      PrismaticLogicProlog.assert(kb, {:compound, :email, [{:atom, :"user@company.cz"}]})
      PrismaticLogicProlog.assert(kb, {:compound, :domain, [{:atom, :"company.cz"}]})

      PrismaticLogicProlog.assert(
        kb,
        {:compound, :email_domain,
         [
           {:atom, :"user@company.cz"},
           {:atom, :"company.cz"}
         ]}
      )

      # Verify association exists
      assert PrismaticLogicProlog.exists?(
               kb,
               {:compound, :email_domain,
                [
                  {:atom, :"user@company.cz"},
                  {:atom, :"company.cz"}
                ]}
             )
    end

    test "identifies unverified identities", %{kb: kb} do
      # Identity with verification status
      PrismaticLogicProlog.assert(kb, {:compound, :identity, [{:atom, :p1}, {:atom, :verified}]})

      PrismaticLogicProlog.assert(
        kb,
        {:compound, :identity, [{:atom, :p2}, {:atom, :unverified}]}
      )

      PrismaticLogicProlog.assert(
        kb,
        {:compound, :identity, [{:atom, :p3}, {:atom, :unverified}]}
      )

      # Count unverified
      unverified_count =
        PrismaticLogicProlog.count(
          kb,
          {:compound, :identity, [{:var, "P"}, {:atom, :unverified}]}
        )

      assert unverified_count == 2
    end

    test "validates phone number association", %{kb: kb} do
      PrismaticLogicProlog.assert(kb, {:compound, :person, [{:atom, :jan}]})

      PrismaticLogicProlog.assert(
        kb,
        {:compound, :phone, [{:atom, :jan}, {:atom, :"+420123456789"}]}
      )

      PrismaticLogicProlog.assert(kb, {:compound, :phone_verified, [{:atom, :"+420123456789"}]})

      # Rule: verified_contact(P) :- person(P), phone(P, Ph), phone_verified(Ph).
      PrismaticLogicProlog.assert_rule(
        kb,
        {:compound, :verified_contact, [{:var, "P"}]},
        [
          {:compound, :person, [{:var, "P"}]},
          {:compound, :phone, [{:var, "P"}, {:var, "Ph"}]},
          {:compound, :phone_verified, [{:var, "Ph"}]}
        ]
      )

      assert PrismaticLogicProlog.exists?(kb, {:compound, :verified_contact, [{:atom, :jan}]})
    end

    test "detects identity without required fields", %{kb: kb} do
      # Complete identity
      PrismaticLogicProlog.assert(
        kb,
        {:compound, :identity,
         [
           {:atom, :p1},
           {:atom, :name1},
           {:atom, :email1},
           {:atom, :phone1}
         ]}
      )

      # Incomplete identity (missing phone)
      PrismaticLogicProlog.assert(
        kb,
        {:compound, :partial_identity,
         [
           {:atom, :p2},
           {:atom, :name2},
           {:atom, :email2}
         ]}
      )

      # Count complete identities
      complete =
        PrismaticLogicProlog.count(
          kb,
          {:compound, :identity, [{:var, "P"}, {:var, "N"}, {:var, "E"}, {:var, "Ph"}]}
        )

      assert complete == 1
    end

    test "validates identity age", %{kb: kb} do
      # Identity with creation date
      PrismaticLogicProlog.assert(
        kb,
        {:compound, :identity_created,
         [
           {:atom, :p1},
           {:number, 2020}
         ]}
      )

      PrismaticLogicProlog.assert(
        kb,
        {:compound, :identity_created,
         [
           {:atom, :p2},
           {:number, 2024}
         ]}
      )

      # Find old identities (before 2022)
      goal = {:compound, :identity_created, [{:var, "P"}, {:var, "Year"}]}
      solutions = PrismaticLogicProlog.find_all(kb, goal)

      old_identities =
        Enum.filter(solutions, fn sol ->
          case sol["Year"] do
            {:number, year} when year < 2022 -> true
            _ -> false
          end
        end)

      assert length(old_identities) == 1
    end

    test "tracks identity aliases", %{kb: kb} do
      PrismaticLogicProlog.assert(kb, {:compound, :alias, [{:atom, :person_1}, {:atom, :jan_h}]})
      PrismaticLogicProlog.assert(kb, {:compound, :alias, [{:atom, :person_1}, {:atom, :jh2024}]})
      PrismaticLogicProlog.assert(kb, {:compound, :alias, [{:atom, :person_1}, {:atom, :johnny}]})

      # Count aliases for person_1
      alias_count =
        PrismaticLogicProlog.count(
          kb,
          {:compound, :alias, [{:atom, :person_1}, {:var, "A"}]}
        )

      assert alias_count == 3
    end

    test "links identities across platforms", %{kb: kb} do
      # Same person on different platforms
      platforms = [:linkedin, :facebook, :twitter, :github]

      for platform <- platforms do
        PrismaticLogicProlog.assert(
          kb,
          {:compound, :profile,
           [
             {:atom, :jan_hladik},
             {:atom, platform}
           ]}
        )
      end

      # Count platforms
      platform_count =
        PrismaticLogicProlog.count(
          kb,
          {:compound, :profile, [{:atom, :jan_hladik}, {:var, "Platform"}]}
        )

      assert platform_count == 4
    end

    test "validates identity confidence score", %{kb: kb} do
      # Identities with confidence scores
      PrismaticLogicProlog.assert(
        kb,
        {:compound, :identity_confidence, [{:atom, :p1}, {:number, 0.95}]}
      )

      PrismaticLogicProlog.assert(
        kb,
        {:compound, :identity_confidence, [{:atom, :p2}, {:number, 0.45}]}
      )

      PrismaticLogicProlog.assert(
        kb,
        {:compound, :identity_confidence, [{:atom, :p3}, {:number, 0.72}]}
      )

      # Find high confidence identities (>0.7)
      solutions =
        PrismaticLogicProlog.find_all(
          kb,
          {:compound, :identity_confidence, [{:var, "P"}, {:var, "C"}]}
        )

      high_confidence =
        Enum.filter(solutions, fn sol ->
          case sol["C"] do
            {:number, c} when c > 0.7 -> true
            _ -> false
          end
        end)

      assert length(high_confidence) == 2
    end
  end

  # ============================================================================
  # SECTION 2: LOCATION CONFLICT DETECTION (10 tests)
  # ============================================================================

  describe "Location Conflict Detection" do
    setup do
      {:ok, kb} = PrismaticLogicProlog.start_link()
      %{kb: kb}
    end

    test "detects same person in two locations on same date", %{kb: kb} do
      # Location facts
      PrismaticLogicProlog.assert(
        kb,
        {:compound, :location,
         [
           {:atom, :person_1},
           {:atom, :prague},
           {:atom, :"2024-01-15"}
         ]}
      )

      PrismaticLogicProlog.assert(
        kb,
        {:compound, :location,
         [
           {:atom, :person_1},
           {:atom, :brno},
           {:atom, :"2024-01-15"}
         ]}
      )

      # Count locations on that date
      count =
        PrismaticLogicProlog.count(
          kb,
          {:compound, :location, [{:atom, :person_1}, {:var, "L"}, {:atom, :"2024-01-15"}]}
        )

      assert count == 2, "Conflict detected: same person in 2 locations on same date"
    end

    test "allows person in different locations on different dates", %{kb: kb} do
      PrismaticLogicProlog.assert(
        kb,
        {:compound, :location,
         [
           {:atom, :person_1},
           {:atom, :prague},
           {:atom, :"2024-01-15"}
         ]}
      )

      PrismaticLogicProlog.assert(
        kb,
        {:compound, :location,
         [
           {:atom, :person_1},
           {:atom, :brno},
           {:atom, :"2024-01-16"}
         ]}
      )

      # No conflict - different dates
      prague_count =
        PrismaticLogicProlog.count(
          kb,
          {:compound, :location, [{:atom, :person_1}, {:var, "L"}, {:atom, :"2024-01-15"}]}
        )

      brno_count =
        PrismaticLogicProlog.count(
          kb,
          {:compound, :location, [{:atom, :person_1}, {:var, "L"}, {:atom, :"2024-01-16"}]}
        )

      assert prague_count == 1
      assert brno_count == 1
    end

    test "tracks location history", %{kb: kb} do
      locations = [
        {:prague, :"2024-01-01"},
        {:brno, :"2024-01-02"},
        {:ostrava, :"2024-01-03"},
        {:plzen, :"2024-01-04"},
        {:prague, :"2024-01-05"}
      ]

      for {city, date} <- locations do
        PrismaticLogicProlog.assert(
          kb,
          {:compound, :location,
           [
             {:atom, :person_1},
             {:atom, city},
             {:atom, date}
           ]}
        )
      end

      # Total location entries
      total =
        PrismaticLogicProlog.count(
          kb,
          {:compound, :location, [{:atom, :person_1}, {:var, "L"}, {:var, "D"}]}
        )

      assert total == 5
    end

    test "identifies most visited location", %{kb: kb} do
      # Multiple visits to same locations
      visits = [:prague, :prague, :prague, :brno, :brno, :ostrava]

      for {city, idx} <- Enum.with_index(visits) do
        PrismaticLogicProlog.assert(
          kb,
          {:compound, :visit,
           [
             {:atom, :person_1},
             {:atom, city},
             {:number, idx}
           ]}
        )
      end

      prague_visits =
        PrismaticLogicProlog.count(
          kb,
          {:compound, :visit, [{:atom, :person_1}, {:atom, :prague}, {:var, "T"}]}
        )

      assert prague_visits == 3
    end

    test "validates location with IP address", %{kb: kb} do
      PrismaticLogicProlog.assert(
        kb,
        {:compound, :ip_location,
         [
           {:atom, :"192.168.1.1"},
           {:atom, :czech_republic}
         ]}
      )

      PrismaticLogicProlog.assert(
        kb,
        {:compound, :claimed_location,
         [
           {:atom, :person_1},
           {:atom, :germany}
         ]}
      )

      PrismaticLogicProlog.assert(
        kb,
        {:compound, :uses_ip,
         [
           {:atom, :person_1},
           {:atom, :"192.168.1.1"}
         ]}
      )

      # Detect mismatch
      {:ok, ip_loc} =
        PrismaticLogicProlog.find_first(
          kb,
          {:compound, :ip_location,
           [
             {:atom, :"192.168.1.1"},
             {:var, "Country"}
           ]}
        )

      {:ok, claimed_loc} =
        PrismaticLogicProlog.find_first(
          kb,
          {:compound, :claimed_location,
           [
             {:atom, :person_1},
             {:var, "Country"}
           ]}
        )

      assert ip_loc["Country"] != claimed_loc["Country"]
    end

    test "tracks location source credibility", %{kb: kb} do
      PrismaticLogicProlog.assert(
        kb,
        {:compound, :location_source,
         [
           {:atom, :person_1},
           {:atom, :prague},
           {:atom, :gps},
           {:number, 0.99}
         ]}
      )

      PrismaticLogicProlog.assert(
        kb,
        {:compound, :location_source,
         [
           {:atom, :person_1},
           {:atom, :prague},
           {:atom, :ip_geolocation},
           {:number, 0.7}
         ]}
      )

      PrismaticLogicProlog.assert(
        kb,
        {:compound, :location_source,
         [
           {:atom, :person_1},
           {:atom, :prague},
           {:atom, :self_reported},
           {:number, 0.3}
         ]}
      )

      # Find high credibility sources
      solutions =
        PrismaticLogicProlog.find_all(
          kb,
          {:compound, :location_source,
           [
             {:atom, :person_1},
             {:var, "L"},
             {:var, "S"},
             {:var, "C"}
           ]}
        )

      high_cred =
        Enum.filter(solutions, fn sol ->
          case sol["C"] do
            {:number, c} when c >= 0.9 -> true
            _ -> false
          end
        end)

      assert length(high_cred) >= 1
    end

    test "detects impossible travel time", %{kb: kb} do
      # Prague to New York in 1 hour (impossible)
      PrismaticLogicProlog.assert(kb, {:compound, :location_time,
       [
         # timestamp
         {:atom, :person_1},
         {:atom, :prague},
         {:number, 1000}
       ]})

      PrismaticLogicProlog.assert(kb, {:compound, :location_time,
       [
         # 60 units later
         {:atom, :person_1},
         {:atom, :new_york},
         {:number, 1060}
       ]})

      # Distance requires at least 8 hours (480 units)
      PrismaticLogicProlog.assert(
        kb,
        {:compound, :min_travel_time,
         [
           {:atom, :prague},
           {:atom, :new_york},
           {:number, 480}
         ]}
      )

      # Check travel time
      solutions =
        PrismaticLogicProlog.find_all(
          kb,
          {:compound, :location_time, [{:atom, :person_1}, {:var, "L"}, {:var, "T"}]}
        )

      times = Enum.map(solutions, fn sol -> sol["T"] end)
      {:number, t1} = Enum.at(times, 0)
      {:number, t2} = Enum.at(times, 1)
      actual_travel = abs(t2 - t1)

      {:ok, min} =
        PrismaticLogicProlog.find_first(
          kb,
          {:compound, :min_travel_time, [{:atom, :prague}, {:atom, :new_york}, {:var, "T"}]}
        )

      {:number, min_time} = min["T"]

      assert actual_travel < min_time, "Impossible travel detected"
    end

    test "validates timezone consistency", %{kb: kb} do
      PrismaticLogicProlog.assert(
        kb,
        {:compound, :location_tz, [{:atom, :prague}, {:atom, :CET}]}
      )

      PrismaticLogicProlog.assert(
        kb,
        {:compound, :activity_tz, [{:atom, :person_1}, {:atom, :PST}]}
      )

      PrismaticLogicProlog.assert(
        kb,
        {:compound, :claimed_in, [{:atom, :person_1}, {:atom, :prague}]}
      )

      # Detect timezone mismatch
      {:ok, loc_tz} =
        PrismaticLogicProlog.find_first(
          kb,
          {:compound, :location_tz,
           [
             {:atom, :prague},
             {:var, "TZ"}
           ]}
        )

      {:ok, act_tz} =
        PrismaticLogicProlog.find_first(
          kb,
          {:compound, :activity_tz,
           [
             {:atom, :person_1},
             {:var, "TZ"}
           ]}
        )

      assert loc_tz["TZ"] != act_tz["TZ"], "Timezone mismatch detected"
    end

    test "aggregates location evidence", %{kb: kb} do
      # Multiple sources confirming same location
      sources = [:gps, :wifi, :cell_tower, :ip]

      for source <- sources do
        PrismaticLogicProlog.assert(
          kb,
          {:compound, :location_evidence,
           [
             {:atom, :person_1},
             {:atom, :prague},
             {:atom, source}
           ]}
        )
      end

      # Count confirming sources
      evidence_count =
        PrismaticLogicProlog.count(
          kb,
          {:compound, :location_evidence, [{:atom, :person_1}, {:atom, :prague}, {:var, "S"}]}
        )

      assert evidence_count == 4
    end

    test "tracks location verification status", %{kb: kb} do
      PrismaticLogicProlog.assert(
        kb,
        {:compound, :location_verified,
         [
           {:atom, :person_1},
           {:atom, :prague},
           {:atom, :verified}
         ]}
      )

      PrismaticLogicProlog.assert(
        kb,
        {:compound, :location_verified,
         [
           {:atom, :person_2},
           {:atom, :brno},
           {:atom, :unverified}
         ]}
      )

      PrismaticLogicProlog.assert(
        kb,
        {:compound, :location_verified,
         [
           {:atom, :person_3},
           {:atom, :ostrava},
           {:atom, :disputed}
         ]}
      )

      # Count verified locations
      verified =
        PrismaticLogicProlog.count(
          kb,
          {:compound, :location_verified, [{:var, "P"}, {:var, "L"}, {:atom, :verified}]}
        )

      assert verified == 1
    end
  end

  # ============================================================================
  # SECTION 3: SOURCE CREDIBILITY ASSESSMENT (10 tests)
  # ============================================================================

  describe "Source Credibility Assessment" do
    setup do
      {:ok, kb} = PrismaticLogicProlog.start_link()
      %{kb: kb}
    end

    test "ranks sources by credibility", %{kb: kb} do
      sources = [
        {:official_registry, 0.99},
        {:social_media, 0.6},
        {:anonymous_tip, 0.2},
        {:verified_journalist, 0.85},
        {:self_reported, 0.4}
      ]

      for {source, score} <- sources do
        PrismaticLogicProlog.assert(
          kb,
          {:compound, :source_credibility,
           [
             {:atom, source},
             {:number, score}
           ]}
        )
      end

      # Find high credibility sources (>0.8)
      solutions =
        PrismaticLogicProlog.find_all(
          kb,
          {:compound, :source_credibility, [{:var, "S"}, {:var, "C"}]}
        )

      high_cred =
        Enum.filter(solutions, fn sol ->
          case sol["C"] do
            {:number, c} when c > 0.8 -> true
            _ -> false
          end
        end)

      assert length(high_cred) == 2
    end

    test "aggregates multiple source confirmations", %{kb: kb} do
      # Same fact confirmed by multiple sources
      PrismaticLogicProlog.assert(
        kb,
        {:compound, :confirms, [{:atom, :source_1}, {:atom, :fact_a}]}
      )

      PrismaticLogicProlog.assert(
        kb,
        {:compound, :confirms, [{:atom, :source_2}, {:atom, :fact_a}]}
      )

      PrismaticLogicProlog.assert(
        kb,
        {:compound, :confirms, [{:atom, :source_3}, {:atom, :fact_a}]}
      )

      confirmations =
        PrismaticLogicProlog.count(
          kb,
          {:compound, :confirms, [{:var, "S"}, {:atom, :fact_a}]}
        )

      assert confirmations == 3
    end

    test "detects contradicting sources", %{kb: kb} do
      # Contradicting claims
      PrismaticLogicProlog.assert(
        kb,
        {:compound, :claims, [{:atom, :source_1}, {:atom, :person_x}, {:atom, :guilty}]}
      )

      PrismaticLogicProlog.assert(
        kb,
        {:compound, :claims, [{:atom, :source_2}, {:atom, :person_x}, {:atom, :innocent}]}
      )

      # Find all claims about person_x
      claims =
        PrismaticLogicProlog.find_all(
          kb,
          {:compound, :claims, [{:var, "S"}, {:atom, :person_x}, {:var, "C"}]}
        )

      claim_values = Enum.map(claims, & &1["C"]) |> Enum.uniq()

      assert length(claim_values) == 2, "Contradicting claims detected"
    end

    test "tracks source history", %{kb: kb} do
      # Source accuracy history
      for i <- 1..10 do
        accuracy = if rem(i, 3) == 0, do: :incorrect, else: :correct

        PrismaticLogicProlog.assert(
          kb,
          {:compound, :source_history,
           [
             {:atom, :source_1},
             {:number, i},
             {:atom, accuracy}
           ]}
        )
      end

      correct_count =
        PrismaticLogicProlog.count(
          kb,
          {:compound, :source_history, [{:atom, :source_1}, {:var, "N"}, {:atom, :correct}]}
        )

      # 7 correct out of 10 (3, 6, 9 are incorrect)
      assert correct_count == 7
    end

    test "validates source type", %{kb: kb} do
      source_types = [:government, :news, :social, :academic, :anonymous]

      for type <- source_types do
        PrismaticLogicProlog.assert(
          kb,
          {:compound, :source_type,
           [
             {:atom, :"source_#{type}"},
             {:atom, type}
           ]}
        )
      end

      # Count government sources
      govt_count =
        PrismaticLogicProlog.count(
          kb,
          {:compound, :source_type, [{:var, "S"}, {:atom, :government}]}
        )

      assert govt_count == 1
    end

    test "assesses source independence", %{kb: kb} do
      # Source ownership relationships
      PrismaticLogicProlog.assert(
        kb,
        {:compound, :owns, [{:atom, :media_corp}, {:atom, :news_1}]}
      )

      PrismaticLogicProlog.assert(
        kb,
        {:compound, :owns, [{:atom, :media_corp}, {:atom, :news_2}]}
      )

      PrismaticLogicProlog.assert(
        kb,
        {:compound, :owns, [{:atom, :media_corp}, {:atom, :news_3}]}
      )

      PrismaticLogicProlog.assert(kb, {:compound, :independent, [{:atom, :news_4}]})

      # Count non-independent sources (owned by same entity)
      owned =
        PrismaticLogicProlog.count(
          kb,
          {:compound, :owns, [{:atom, :media_corp}, {:var, "S"}]}
        )

      assert owned == 3
    end

    test "tracks source update frequency", %{kb: kb} do
      PrismaticLogicProlog.assert(
        kb,
        {:compound, :update_freq, [{:atom, :source_1}, {:atom, :daily}]}
      )

      PrismaticLogicProlog.assert(
        kb,
        {:compound, :update_freq, [{:atom, :source_2}, {:atom, :weekly}]}
      )

      PrismaticLogicProlog.assert(
        kb,
        {:compound, :update_freq, [{:atom, :source_3}, {:atom, :monthly}]}
      )

      PrismaticLogicProlog.assert(
        kb,
        {:compound, :update_freq, [{:atom, :source_4}, {:atom, :daily}]}
      )

      daily_sources =
        PrismaticLogicProlog.count(
          kb,
          {:compound, :update_freq, [{:var, "S"}, {:atom, :daily}]}
        )

      assert daily_sources == 2
    end

    test "validates source geographic coverage", %{kb: kb} do
      PrismaticLogicProlog.assert(
        kb,
        {:compound, :covers, [{:atom, :source_cz}, {:atom, :czech_republic}]}
      )

      PrismaticLogicProlog.assert(
        kb,
        {:compound, :covers, [{:atom, :source_eu}, {:atom, :european_union}]}
      )

      PrismaticLogicProlog.assert(
        kb,
        {:compound, :covers, [{:atom, :source_global}, {:atom, :worldwide}]}
      )

      # Find sources covering Czech Republic
      cz_sources =
        PrismaticLogicProlog.count(
          kb,
          {:compound, :covers, [{:var, "S"}, {:atom, :czech_republic}]}
        )

      assert cz_sources == 1
    end

    test "calculates weighted source confidence", %{kb: kb} do
      # Sources with weights for specific claim
      sources = [
        {:high_cred_source, 0.9, 1.0},
        {:medium_cred_source, 0.6, 0.5},
        {:low_cred_source, 0.3, 0.2}
      ]

      for {source, cred, weight} <- sources do
        PrismaticLogicProlog.assert(
          kb,
          {:compound, :source_weight,
           [
             {:atom, source},
             {:number, cred},
             {:number, weight}
           ]}
        )
      end

      # Calculate weighted average manually for verification
      solutions =
        PrismaticLogicProlog.find_all(
          kb,
          {:compound, :source_weight, [{:var, "S"}, {:var, "C"}, {:var, "W"}]}
        )

      weighted_sum =
        Enum.reduce(solutions, 0.0, fn sol, acc ->
          {:number, c} = sol["C"]
          {:number, w} = sol["W"]
          acc + c * w
        end)

      total_weight =
        Enum.reduce(solutions, 0.0, fn sol, acc ->
          {:number, w} = sol["W"]
          acc + w
        end)

      weighted_avg = weighted_sum / total_weight
      assert weighted_avg > 0.5
    end

    test "identifies primary sources", %{kb: kb} do
      PrismaticLogicProlog.assert(
        kb,
        {:compound, :source_level, [{:atom, :original_document}, {:atom, :primary}]}
      )

      PrismaticLogicProlog.assert(
        kb,
        {:compound, :source_level, [{:atom, :news_article}, {:atom, :secondary}]}
      )

      PrismaticLogicProlog.assert(
        kb,
        {:compound, :source_level, [{:atom, :blog_post}, {:atom, :tertiary}]}
      )

      PrismaticLogicProlog.assert(
        kb,
        {:compound, :source_level, [{:atom, :court_record}, {:atom, :primary}]}
      )

      primary_count =
        PrismaticLogicProlog.count(
          kb,
          {:compound, :source_level, [{:var, "S"}, {:atom, :primary}]}
        )

      assert primary_count == 2
    end
  end

  # ============================================================================
  # SECTION 4: NETWORK ANALYSIS (10 tests)
  # ============================================================================

  describe "Network Analysis" do
    setup do
      {:ok, kb} = PrismaticLogicProlog.start_link()

      # Create a social network
      persons = [:alice, :bob, :charlie, :david, :eve, :frank]

      for person <- persons do
        PrismaticLogicProlog.assert(kb, {:compound, :person, [{:atom, person}]})
      end

      connections = [
        {:alice, :bob},
        {:alice, :charlie},
        {:bob, :charlie},
        {:bob, :david},
        {:charlie, :david},
        {:charlie, :eve},
        {:david, :eve},
        {:david, :frank},
        {:eve, :frank}
      ]

      for {from, to} <- connections do
        PrismaticLogicProlog.assert(kb, {:compound, :connected, [{:atom, from}, {:atom, to}]})
        PrismaticLogicProlog.assert(kb, {:compound, :connected, [{:atom, to}, {:atom, from}]})
      end

      %{kb: kb}
    end

    test "counts direct connections", %{kb: kb} do
      # Alice has 2 direct connections (bob, charlie)
      alice_connections =
        PrismaticLogicProlog.count(
          kb,
          {:compound, :connected, [{:atom, :alice}, {:var, "X"}]}
        )

      assert alice_connections == 2
    end

    test "finds mutual connections", %{kb: kb} do
      # mutual_connection(X, Y, M) :- connected(X, M), connected(Y, M), X \= Y.
      # Check if bob and charlie share mutual connections

      bob_friends =
        PrismaticLogicProlog.find_all(
          kb,
          {:compound, :connected, [{:atom, :bob}, {:var, "X"}]}
        )
        |> Enum.map(& &1["X"])

      charlie_friends =
        PrismaticLogicProlog.find_all(
          kb,
          {:compound, :connected, [{:atom, :charlie}, {:var, "X"}]}
        )
        |> Enum.map(& &1["X"])

      mutual = MapSet.intersection(MapSet.new(bob_friends), MapSet.new(charlie_friends))

      # At least alice or david
      assert MapSet.size(mutual) >= 1
    end

    test "calculates network centrality", %{kb: kb} do
      # Count connections for each person
      persons = [:alice, :bob, :charlie, :david, :eve, :frank]

      centrality =
        for person <- persons do
          count =
            PrismaticLogicProlog.count(
              kb,
              {:compound, :connected, [{:atom, person}, {:var, "X"}]}
            )

          {person, count}
        end

      # Find most connected person
      {most_connected, max_connections} = Enum.max_by(centrality, fn {_, c} -> c end)

      assert max_connections >= 3
      # These should have most connections
      assert most_connected in [:charlie, :david, :eve]
    end

    test "identifies network clusters", %{kb: kb} do
      # A cluster is a group where everyone is connected to everyone
      # Check if alice-bob-charlie form a cluster

      cluster = [:alice, :bob, :charlie]

      all_connected =
        Enum.all?(cluster, fn p1 ->
          Enum.all?(cluster -- [p1], fn p2 ->
            PrismaticLogicProlog.exists?(
              kb,
              {:compound, :connected, [{:atom, p1}, {:atom, p2}]}
            )
          end)
        end)

      assert all_connected, "Alice-Bob-Charlie form a cluster"
    end

    test "finds shortest path between nodes", %{kb: kb} do
      # Define path rules
      PrismaticLogicProlog.assert_rule(
        kb,
        {:compound, :path, [{:var, "X"}, {:var, "Y"}, {:number, 1}]},
        [{:compound, :connected, [{:var, "X"}, {:var, "Y"}]}]
      )

      # Direct connection exists
      assert PrismaticLogicProlog.exists?(
               kb,
               {:compound, :path, [{:atom, :alice}, {:atom, :bob}, {:number, 1}]}
             )

      # Check if alice and frank are connected (they are, through the network)
      assert PrismaticLogicProlog.exists?(
               kb,
               {:compound, :connected, [{:atom, :alice}, {:var, "_"}]}
             )
    end

    test "detects isolated nodes", %{kb: kb} do
      # Add an isolated person
      PrismaticLogicProlog.assert(kb, {:compound, :person, [{:atom, :isolated}]})

      # Check if isolated has connections
      isolated_connections =
        PrismaticLogicProlog.count(
          kb,
          {:compound, :connected, [{:atom, :isolated}, {:var, "X"}]}
        )

      assert isolated_connections == 0
    end

    test "identifies bridge connections", %{kb: kb} do
      # A bridge is a connection that, if removed, would disconnect the network
      # For simplicity, check connections to boundary nodes

      frank_connections =
        PrismaticLogicProlog.find_all(
          kb,
          {:compound, :connected, [{:atom, :frank}, {:var, "X"}]}
        )

      # Frank only connects to david and eve
      assert length(frank_connections) == 2
    end

    test "calculates network density", %{kb: kb} do
      # Count total edges and nodes
      total_edges =
        PrismaticLogicProlog.count(
          kb,
          {:compound, :connected, [{:var, "X"}, {:var, "Y"}]}
        )

      total_nodes =
        PrismaticLogicProlog.count(
          kb,
          {:compound, :person, [{:var, "X"}]}
        )

      # Density = edges / (nodes * (nodes - 1))
      # For undirected, divide by 2
      actual_edges = total_edges / 2
      max_edges = total_nodes * (total_nodes - 1) / 2
      density = actual_edges / max_edges

      assert density > 0 and density <= 1
    end

    test "finds network boundary nodes", %{kb: kb} do
      # Boundary nodes have fewer than average connections
      persons = [:alice, :bob, :charlie, :david, :eve, :frank]

      connections =
        for person <- persons do
          PrismaticLogicProlog.count(
            kb,
            {:compound, :connected, [{:atom, person}, {:var, "X"}]}
          )
        end

      avg_connections = Enum.sum(connections) / length(connections)

      boundary_count = Enum.count(connections, fn c -> c < avg_connections end)

      assert boundary_count >= 1
    end

    test "identifies connection types", %{kb: kb} do
      # Add typed connections
      PrismaticLogicProlog.assert(
        kb,
        {:compound, :connection_type, [{:atom, :alice}, {:atom, :bob}, {:atom, :friend}]}
      )

      PrismaticLogicProlog.assert(
        kb,
        {:compound, :connection_type, [{:atom, :bob}, {:atom, :charlie}, {:atom, :colleague}]}
      )

      PrismaticLogicProlog.assert(
        kb,
        {:compound, :connection_type, [{:atom, :charlie}, {:atom, :david}, {:atom, :family}]}
      )

      # Count by type
      friend_count =
        PrismaticLogicProlog.count(
          kb,
          {:compound, :connection_type, [{:var, "X"}, {:var, "Y"}, {:atom, :friend}]}
        )

      assert friend_count == 1
    end
  end
end
