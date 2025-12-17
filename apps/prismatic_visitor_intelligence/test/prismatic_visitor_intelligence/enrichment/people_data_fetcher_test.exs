defmodule PrismaticVisitorIntelligence.Enrichment.PeopleDataFetcherTest do
  @moduledoc """
  Comprehensive unit tests for PeopleDataFetcher.
  Tests multi-provider fallback chain, data merging, and API mocking.
  """

  use PrismaticVisitorIntelligence.DataCase, async: true
  import Mox
  import ExUnit.CaptureLog

  alias PrismaticVisitorIntelligence.Enrichment.PeopleDataFetcher
  alias PrismaticVisitorIntelligence.SafeCandidate

  # Setup mocks
  setup :verify_on_exit!

  describe "fetch_person_by_email/1" do
    test "successfully fetches person data from Hunter.io" do
      email = "john.doe@techcorp.com"

      expect(HunterMock, :email_finder, fn ^email ->
        {:ok, %{
          email: email,
          first_name: "John",
          last_name: "Doe",
          full_name: "John Doe",
          position: "VP of Engineering",
          department: "Engineering",
          seniority: "senior",
          linkedin: "https://linkedin.com/in/johndoe",
          twitter: "@johndoe",
          phone_number: nil,
          confidence_score: 95,
          sources: [
            %{domain: "techcorp.com", uri: "https://techcorp.com/team"}
          ]
        }}
      end)

      assert {:ok, person} = PeopleDataFetcher.fetch_person_by_email(email)

      assert person.email == email
      assert person.full_name == "John Doe"
      assert person.position == "VP of Engineering"
      assert person.confidence_score == 95
    end

    test "falls back to PeopleDataLabs on Hunter failure" do
      email = "jane.smith@company.com"

      expect(HunterMock, :email_finder, fn ^email ->
        {:error, "Not found"}
      end)

      expect(PeopleDataLabsMock, :person_lookup, fn ^email ->
        {:ok, %{
          emails: [%{address: email, type: "professional"}],
          names: [%{full: "Jane Smith"}],
          job_title: "Senior Software Engineer",
          job_company: "Company Inc.",
          locations: [%{
            country: "US",
            state: "CA",
            city: "San Francisco"
          }],
          profiles: [
            %{network: "linkedin", url: "linkedin.com/in/janesmith"}
          ]
        }}
      end)

      assert {:ok, person} = PeopleDataFetcher.fetch_person_by_email(email)

      assert person.full_name == "Jane Smith"
      assert person.position == "Senior Software Engineer"
      assert person.company == "Company Inc."
    end

    test "falls back to Lusha as last resort" do
      email = "contact@startup.com"

      expect(HunterMock, :email_finder, fn ^email ->
        {:error, "Not found"}
      end)

      expect(PeopleDataLabsMock, :person_lookup, fn ^email ->
        {:error, "No match"}
      end)

      expect(LushaMock, :person_search, fn ^email ->
        {:ok, %{
          emailAddress: email,
          firstName: "Contact",
          lastName: "Person",
          jobTitle: "Founder",
          company: %{name: "Startup"},
          phoneNumbers: [%{number: "+1-555-0100"}]
        }}
      end)

      assert {:ok, person} = PeopleDataFetcher.fetch_person_by_email(email)

      assert person.position == "Founder"
      assert person.company == "Startup"
      assert "+1-555-0100" in person.phone_numbers
    end

    test "returns error when all providers fail" do
      email = "unknown@nowhere.com"

      expect(HunterMock, :email_finder, fn ^email ->
        {:error, "Not found"}
      end)

      expect(PeopleDataLabsMock, :person_lookup, fn ^email ->
        {:error, "No results"}
      end)

      expect(LushaMock, :person_search, fn ^email ->
        {:error, "Person not found"}
      end)

      log = capture_log(fn ->
        assert {:error, reason} = PeopleDataFetcher.fetch_person_by_email(email)
        assert reason =~ "All providers failed" || reason =~ "No data found"
      end)

      assert log =~ "Failed" || log =~ "Error"
    end
  end

  describe "fetch_by_domain_and_role/2" do
    test "finds matching person by domain and role" do
      domain = "techcorp.com"
      role = "CTO"

      expect(HunterMock, :domain_search, fn ^domain ->
        {:ok, %{
          domain: domain,
          organization: "TechCorp",
          emails: [
            %{
              value: "john.cto@techcorp.com",
              first_name: "John",
              last_name: "Smith",
              position: "Chief Technology Officer",
              department: "Technology",
              seniority: "executive"
            },
            %{
              value: "jane.doe@techcorp.com",
              first_name: "Jane",
              last_name: "Doe",
              position: "Engineering Manager",
              department: "Engineering"
            }
          ]
        }}
      end)

      assert {:ok, person} = PeopleDataFetcher.fetch_by_domain_and_role(domain, role)

      assert person.email == "john.cto@techcorp.com"
      assert person.position == "Chief Technology Officer"
      assert person.seniority == "executive"
    end

    test "matches role variations and synonyms" do
      domain = "company.com"

      test_cases = [
        {"VP Engineering", ["VP of Engineering", "Vice President Engineering", "Engineering VP"]},
        {"CTO", ["Chief Technology Officer", "Chief Technical Officer"]},
        {"Developer", ["Software Developer", "Software Engineer", "Programmer"]},
        {"PM", ["Product Manager", "Product Management"]}
      ]

      for {search_role, matching_titles} <- test_cases do
        for matching_title <- matching_titles do
          expect(HunterMock, :domain_search, fn ^domain ->
            {:ok, %{
              emails: [
                %{
                  value: "person@company.com",
                  position: matching_title
                }
              ]
            }}
          end)

          {:ok, person} = PeopleDataFetcher.fetch_by_domain_and_role(domain, search_role)
          assert person.position == matching_title
        end
      end
    end

    test "ranks multiple matches by relevance" do
      domain = "bigcorp.com"
      role = "Engineering Manager"

      expect(HunterMock, :domain_search, fn ^domain ->
        {:ok, %{
          emails: [
            %{
              value: "junior.eng@bigcorp.com",
              position: "Junior Engineer",
              seniority: "junior"
            },
            %{
              value: "senior.mgr@bigcorp.com",
              position: "Senior Engineering Manager",
              seniority: "senior"
            },
            %{
              value: "eng.mgr@bigcorp.com",
              position: "Engineering Manager",
              seniority: "middle"
            },
            %{
              value: "vp.eng@bigcorp.com",
              position: "VP of Engineering",
              seniority: "executive"
            }
          ]
        }}
      end)

      assert {:ok, matches} = PeopleDataFetcher.fetch_all_by_domain_and_role(domain, role)

      # Should return Engineering Manager first (exact match)
      assert hd(matches).email == "eng.mgr@bigcorp.com"

      # Then Senior Engineering Manager (contains search term)
      assert Enum.at(matches, 1).email == "senior.mgr@bigcorp.com"
    end
  end

  describe "data merging from multiple providers" do
    test "merges complementary data from different sources" do
      email = "merge@test.com"

      hunter_data = %{
        email: email,
        first_name: "John",
        last_name: "Merge",
        position: "Director",
        confidence_score: 85
      }

      pdl_data = %{
        emails: [%{address: email}],
        names: [%{full: "John M. Merge"}],
        job_title: "Director of Engineering",
        job_company: "Test Corp",
        locations: [%{city: "San Francisco", state: "CA"}],
        profiles: [
          %{network: "linkedin", url: "linkedin.com/in/johnmerge"},
          %{network: "github", username: "jmerge"}
        ]
      }

      lusha_data = %{
        emailAddress: email,
        phoneNumbers: [%{number: "+1-555-0123"}],
        company: %{
          name: "Test Corporation",
          industry: "Technology",
          size: "500-1000"
        }
      }

      merged = PeopleDataFetcher.merge_person_data([hunter_data, pdl_data, lusha_data])

      assert merged.email == email
      assert merged.full_name == "John M. Merge"  # Most complete name
      assert merged.position == "Director of Engineering"  # Most detailed title
      assert merged.company == "Test Corporation"  # Most complete company name
      assert merged.location.city == "San Francisco"
      assert "+1-555-0123" in merged.phone_numbers
      assert merged.linkedin_url == "linkedin.com/in/johnmerge"
      assert merged.github_username == "jmerge"
      assert merged.confidence_score == 85
    end

    test "deduplicates and normalizes data" do
      duplicate_data = [
        %{
          email: "test@example.com",
          full_name: "John Doe",
          phone_numbers: ["+1-555-0100", "555-0100", "+15550100"]
        },
        %{
          email: "TEST@EXAMPLE.COM",
          full_name: "john doe",
          phone_numbers: ["(555) 0100", "1-555-0100"]
        }
      ]

      normalized = PeopleDataFetcher.normalize_and_deduplicate(duplicate_data)

      assert normalized.email == "test@example.com"  # Lowercase
      assert normalized.full_name == "John Doe"  # Proper case
      assert length(normalized.phone_numbers) == 1  # Deduplicated
      assert hd(normalized.phone_numbers) == "+15550100"  # Normalized format
    end
  end

  describe "SafeCandidate conversion" do
    test "converts person data to SafeCandidate" do
      person_data = %{
        email: "safe@candidate.com",
        full_name: "Safe Candidate",
        position: "Engineering Manager",
        company: "SafeCorp",
        confidence_score: 90,
        linkedin_url: "linkedin.com/in/safe",
        metadata: %{
          source: "hunter",
          enriched_at: DateTime.utc_now()
        }
      }

      safe_candidate = PeopleDataFetcher.to_safe_candidate(person_data)

      assert %SafeCandidate{} = safe_candidate
      assert safe_candidate.email == "safe@candidate.com"
      assert safe_candidate.name == "Safe Candidate"
      assert safe_candidate.title == "Engineering Manager"
      assert safe_candidate.confidence == 0.9  # Converted from percentage
      assert safe_candidate.provider == "hunter"
      assert safe_candidate.metadata.linkedin_url == "linkedin.com/in/safe"
    end

    test "handles missing fields in SafeCandidate conversion" do
      minimal_data = %{
        email: "minimal@test.com"
      }

      safe_candidate = PeopleDataFetcher.to_safe_candidate(minimal_data)

      assert safe_candidate.email == "minimal@test.com"
      assert safe_candidate.name == nil
      assert safe_candidate.title == nil
      assert safe_candidate.confidence == 0.5  # Default confidence
    end

    test "validates SafeCandidate constraints" do
      invalid_data = %{
        email: "invalid-email",  # Invalid format
        confidence_score: 150  # Out of range
      }

      assert {:error, errors} = PeopleDataFetcher.validate_safe_candidate(invalid_data)
      assert :email in Keyword.keys(errors)
      assert :confidence in Keyword.keys(errors)
    end
  end

  describe "caching and performance" do
    test "caches person lookups by email" do
      email = "cached@person.com"

      expect(HunterMock, :email_finder, 1, fn ^email ->
        {:ok, %{
          email: email,
          full_name: "Cached Person"
        }}
      end)

      # First call - hits API
      {:ok, person1} = PeopleDataFetcher.fetch_person_by_email(email)

      # Second call - uses cache (mock expects only 1 call)
      {:ok, person2} = PeopleDataFetcher.fetch_person_by_email(email)

      assert person1 == person2
    end

    test "batch fetches multiple emails efficiently" do
      emails = for i <- 1..10, do: "person#{i}@batch.com"

      expect(HunterMock, :batch_email_finder, fn ^emails ->
        {:ok,
         Enum.map(emails, fn email ->
           %{
             email: email,
             full_name: "Person #{email}",
             position: "Employee"
           }
         end)}
      end)

      {time, {:ok, results}} = :timer.tc(fn ->
        PeopleDataFetcher.batch_fetch_persons(emails)
      end)

      assert length(results) == 10
      assert time < 500_000  # Should be fast (< 500ms)
    end

    test "implements circuit breaker for failing providers" do
      email = "circuit@test.com"

      # First few calls fail
      for _ <- 1..3 do
        expect(HunterMock, :email_finder, fn ^email ->
          {:error, "Service unavailable"}
        end)
      end

      # Circuit breaker should trip after failures
      results = for _ <- 1..5 do
        PeopleDataFetcher.fetch_with_circuit_breaker(email, :hunter)
      end

      failures = Enum.count(results, fn {status, _} -> status == :error end)
      assert failures >= 3

      # Later calls should be rejected immediately (circuit open)
      last_results = Enum.take(results, -2)
      assert Enum.all?(last_results, fn
        {:error, "Circuit breaker open"} -> true
        _ -> false
      end)
    end
  end

  describe "privacy and compliance" do
    test "redacts sensitive data in logs" do
      email = "sensitive@data.com"

      expect(HunterMock, :email_finder, fn ^email ->
        {:ok, %{
          email: email,
          full_name: "Sensitive User",
          phone_number: "+1-555-0199",
          ssn: "123-45-6789"  # Should never be logged
        }}
      end)

      log = capture_log([level: :debug], fn ->
        PeopleDataFetcher.fetch_person_by_email(email)
      end)

      # Email should be partially redacted
      refute log =~ email
      assert log =~ "sen******@data.com" || not String.contains?(log, email)

      # SSN should never appear
      refute log =~ "123-45-6789"
    end

    test "respects GDPR data retention policies" do
      email = "gdpr@eu-company.com"

      person_data = %{
        email: email,
        full_name: "GDPR User",
        location: %{country: "FR"},  # EU country
        gdpr_consent: false
      }

      result = PeopleDataFetcher.store_if_compliant(person_data)

      # Should not store without consent for EU users
      assert {:error, "GDPR consent required"} = result
    end

    test "anonymizes data when required" do
      person_data = %{
        email: "anon@test.com",
        full_name: "John Doe",
        phone_number: "+1-555-0123",
        require_anonymization: true
      }

      anonymized = PeopleDataFetcher.anonymize_person_data(person_data)

      assert anonymized.email =~ ~r/\*{3,}@/
      assert anonymized.full_name == "J*** D**"
      assert anonymized.phone_number =~ ~r/\*{4}$/
    end
  end

  describe "error handling and recovery" do
    test "handles rate limiting gracefully" do
      email = "ratelimit@test.com"

      expect(HunterMock, :email_finder, fn ^email ->
        {:error, %{status: 429, message: "Rate limit exceeded", retry_after: 60}}
      end)

      log = capture_log(fn ->
        result = PeopleDataFetcher.fetch_with_rate_limit_handling(email)

        assert {:error, reason} = result
        assert reason =~ "rate limit" || reason =~ "Rate limit"
      end)

      assert log =~ "Rate limit" || log =~ "retry"
    end

    test "validates API responses" do
      email = "malformed@test.com"

      test_cases = [
        %{},  # Empty response
        %{email: "different@email.com"},  # Email mismatch
        %{email: email, full_name: ""},  # Empty name
        %{email: email, confidence_score: -10}  # Invalid confidence
      ]

      for invalid_response <- test_cases do
        expect(HunterMock, :email_finder, fn ^email ->
          {:ok, invalid_response}
        end)

        result = PeopleDataFetcher.fetch_and_validate(email)
        assert {:error, _reason} = result
      end
    end

    test "handles network timeouts" do
      email = "timeout@test.com"

      expect(HunterMock, :email_finder, fn ^email ->
        Process.sleep(5000)  # Simulate slow response
        {:ok, %{email: email}}
      end)

      result = PeopleDataFetcher.fetch_with_timeout(email, timeout: 100)
      assert {:error, :timeout} = result
    end
  end

  describe "advanced matching algorithms" do
    test "fuzzy matches names with variations" do
      test_cases = [
        {"John Doe", "john doe", 1.0},
        {"John Doe", "J. Doe", 0.8},
        {"John Doe", "John D.", 0.8},
        {"Robert Smith", "Bob Smith", 0.7},  # Nickname
        {"William Johnson", "Bill Johnson", 0.7},
        {"James Wilson", "Jim Wilson", 0.7}
      ]

      for {name1, name2, expected_score} <- test_cases do
        score = PeopleDataFetcher.fuzzy_match_name(name1, name2)
        assert_in_delta score, expected_score, 0.1
      end
    end

    test "matches role titles with semantic similarity" do
      test_cases = [
        {"Software Engineer", "Software Developer", 0.9},
        {"VP Engineering", "Vice President of Engineering", 0.95},
        {"Product Manager", "PM", 0.8},
        {"Chief Technology Officer", "CTO", 0.95},
        {"Sales Representative", "Account Executive", 0.7}
      ]

      for {title1, title2, expected_score} <- test_cases do
        score = PeopleDataFetcher.semantic_match_title(title1, title2)
        assert_in_delta score, expected_score, 0.15
      end
    end
  end
end