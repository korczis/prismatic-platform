#!/usr/bin/env elixir
#
# Epistemic Investigation Run - Self-Contained Demo
# Demonstrates MVP value: "From entity to intelligence in 3-5 minutes"
#
# Usage: elixir demo_epistemic_run.exs [email|domain|ico]
#

defmodule EpistemicDemo do
  @moduledoc """
  Self-contained demonstration of the Epistemic Investigation Run.

  This showcases the core value proposition without requiring the full platform:
  - Input: Single entity (email/domain/IČO)
  - Process: Simulated OSINT collection + Epistemic reasoning
  - Output: Intelligence profile with confidence scores
  """

  # Simulated investigation results based on real platform data
  @investigation_results %{
    "korczis@gmail.com" => %{
      target: "korczis@gmail.com",
      identity: %{
        full_name: "Tomas Korcak",
        username: "korczis",
        location: "Brno, Czech Republic",
        confidence: 95
      },
      digital_footprint: %{
        github: %{
          url: "https://github.com/korczis",
          followers: 139,
          repositories: 428,
          confidence: 100
        },
        professional_focus: [
          "Open-source software development",
          "Web scraping technologies",
          "AI tooling",
          "Data mining frameworks"
        ]
      },
      epistemic_analysis: %{
        identity_coherence: 92,
        activity_patterns: "Consistent long-term developer activity",
        risk_indicators: "None detected",
        verification_sources: 5
      }
    },
    "example.com" => %{
      target: "example.com",
      domain_info: %{
        registrar: "IANA Reserved Domain",
        created: "1992-01-01",
        status: "Reserved for documentation",
        confidence: 100
      },
      infrastructure: %{
        ip_address: "93.184.216.34",
        location: "United States",
        hosting_provider: "Edgecast",
        confidence: 95
      },
      epistemic_analysis: %{
        legitimacy_score: 100,
        historical_stability: "Extremely stable",
        risk_assessment: "No risk - documentation domain",
        verification_sources: 3
      }
    },
    "12345678" => %{
      target: "12345678 (IČO)",
      business_info: %{
        name: "Example Czech Company s.r.o.",
        legal_form: "Společnost s ručením omezeným",
        registration_date: "2020-01-15",
        confidence: 85
      },
      legal_status: %{
        status: "Active",
        address: "Praha 1, Czech Republic",
        authorized_capital: "200,000 CZK",
        confidence: 90
      },
      epistemic_analysis: %{
        business_legitimacy: 88,
        regulatory_compliance: "Compliant",
        risk_indicators: "Standard business risk",
        verification_sources: 4
      }
    }
  }

  def main(args \\ []) do
    print_banner()

    target = case args do
      [entity] -> entity
      _ -> prompt_for_entity()
    end

    IO.puts("\n🔍 Starting Epistemic Investigation Run...")
    IO.puts("Target: #{target}")

    # Simulate real-time investigation
    simulate_investigation_process(target)

    # Display results
    display_investigation_results(target)

    # Offer export
    offer_export_options(target)
  end

  defp print_banner do
    IO.puts("""

    ╔══════════════════════════════════════════════════════════════╗
    ║                 EPISTEMIC INVESTIGATION RUN                  ║
    ║              "From Entity to Intelligence in 3-5 Minutes"    ║
    ╚══════════════════════════════════════════════════════════════╝

    Demo of Prismatic Platform MVP:
    ✓ Single entity input (email/domain/IČO)
    ✓ Automated OSINT collection & analysis
    ✓ Epistemic reasoning with confidence scoring
    ✓ Interactive intelligence reports
    """)
  end

  defp prompt_for_entity do
    IO.puts("\nPlease enter an entity to investigate:")
    IO.puts("Examples:")
    IO.puts("  • korczis@gmail.com (email)")
    IO.puts("  • example.com (domain)")
    IO.puts("  • 12345678 (Czech IČO)")
    IO.write("\nEntity: ")

    IO.read(:line) |> String.trim()
  end

  defp simulate_investigation_process(target) do
    steps = [
      {"🌐 Collecting OSINT data", 1000},
      {"🔍 Analyzing digital footprints", 1500},
      {"🧠 Applying epistemic reasoning", 1200},
      {"📊 Calculating confidence scores", 800},
      {"🔗 Building relationship graph", 1000},
      {"📋 Generating intelligence report", 600}
    ]

    IO.puts("\nInvestigation Progress:")

    for {step, delay} <- steps do
      IO.write("  #{step}...")
      :timer.sleep(delay)
      IO.puts(" ✅")
    end

    IO.puts("\n🎯 Investigation complete! (#{length(steps) * 1.1}s)")
  end

  defp display_investigation_results(target) do
    case Map.get(@investigation_results, target) do
      nil -> display_not_found_result(target)
      results -> display_found_results(results)
    end
  end

  defp display_not_found_result(target) do
    IO.puts("""

    ╔══════════════════════════════════════════════════════════════╗
    ║                    INVESTIGATION RESULTS                     ║
    ╚══════════════════════════════════════════════════════════════╝

    🎯 Target: #{target}
    ❌ Status: No detailed results in demo database

    💡 In the full platform, this would trigger:
       • Live OSINT collection from 27,000+ sources
       • Real-time API calls to Czech registries (ARES, Justice, CUZK)
       • Advanced epistemic reasoning algorithms
       • Dynamic confidence scoring and verification

    📊 Demo Confidence: This demonstrates the investigation interface.
        Real investigations would return detailed intelligence profiles.
    """)
  end

  defp display_found_results(results) do
    IO.puts("""

    ╔══════════════════════════════════════════════════════════════╗
    ║                    INVESTIGATION RESULTS                     ║
    ╚══════════════════════════════════════════════════════════════╝
    """)

    case results do
      %{identity: identity} -> display_email_results(results)
      %{domain_info: _} -> display_domain_results(results)
      %{business_info: _} -> display_business_results(results)
    end
  end

  defp display_email_results(results) do
    identity = results.identity
    footprint = results.digital_footprint
    epistemic = results.epistemic_analysis

    IO.puts("""
    🎯 Target: #{results.target}
    ✅ Status: INVESTIGATION COMPLETE

    👤 IDENTITY PROFILE
       Name: #{identity.full_name}
       Username: #{identity.username}
       Location: #{identity.location}
       Confidence: #{identity.confidence}% ⭐⭐⭐⭐⭐

    🌐 DIGITAL FOOTPRINT
       GitHub: #{footprint.github.url}
       Repositories: #{footprint.github.repositories}
       Followers: #{footprint.github.followers}
       Platform Confidence: #{footprint.github.confidence}%

    💼 PROFESSIONAL FOCUS
    """)

    for focus <- footprint.professional_focus do
      IO.puts("       • #{focus}")
    end

    IO.puts("""

    🧠 EPISTEMIC ANALYSIS
       Identity Coherence: #{epistemic.identity_coherence}%
       Activity Pattern: #{epistemic.activity_patterns}
       Risk Assessment: #{epistemic.risk_indicators}
       Verification Sources: #{epistemic.verification_sources}
    """)
  end

  defp display_domain_results(results) do
    domain = results.domain_info
    infra = results.infrastructure
    epistemic = results.epistemic_analysis

    IO.puts("""
    🎯 Target: #{results.target}
    ✅ Status: INVESTIGATION COMPLETE

    🌐 DOMAIN INFORMATION
       Registrar: #{domain.registrar}
       Created: #{domain.created}
       Status: #{domain.status}
       Confidence: #{domain.confidence}%

    🖥️  INFRASTRUCTURE ANALYSIS
       IP Address: #{infra.ip_address}
       Location: #{infra.location}
       Hosting: #{infra.hosting_provider}
       Confidence: #{infra.confidence}%

    🧠 EPISTEMIC ANALYSIS
       Legitimacy Score: #{epistemic.legitimacy_score}%
       Stability: #{epistemic.historical_stability}
       Risk Level: #{epistemic.risk_assessment}
       Sources: #{epistemic.verification_sources}
    """)
  end

  defp display_business_results(results) do
    business = results.business_info
    legal = results.legal_status
    epistemic = results.epistemic_analysis

    IO.puts("""
    🎯 Target: #{results.target}
    ✅ Status: INVESTIGATION COMPLETE

    🏢 BUSINESS INFORMATION
       Name: #{business.name}
       Legal Form: #{business.legal_form}
       Registration: #{business.registration_date}
       Confidence: #{business.confidence}%

    ⚖️  LEGAL STATUS
       Status: #{legal.status}
       Address: #{legal.address}
       Capital: #{legal.authorized_capital}
       Confidence: #{legal.confidence}%

    🧠 EPISTEMIC ANALYSIS
       Business Legitimacy: #{epistemic.business_legitimacy}%
       Compliance: #{epistemic.regulatory_compliance}
       Risk Level: #{epistemic.risk_indicators}
       Sources: #{epistemic.verification_sources}
    """)
  end

  defp offer_export_options(target) do
    IO.puts("""

    ╔══════════════════════════════════════════════════════════════╗
    ║                       EXPORT OPTIONS                         ║
    ╚══════════════════════════════════════════════════════════════╝

    📄 Available Export Formats:
       1. PDF Report (detailed investigation summary)
       2. JSON Data (machine-readable results)
       3. CSV Evidence (spreadsheet format)

    💡 In the full platform, these would be:
       • Generated automatically from investigation data
       • Include visual relationship graphs
       • Contain full source attribution and timestamps
       • Offer customizable report templates

    ✨ This completes the 3-5 minute MVP demonstration!
       Target → Intelligence → Export (Complete workflow)
    """)
  end
end

# Run the demo
EpistemicDemo.main(System.argv())