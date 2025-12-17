defmodule PrismaticVisitorIntelligence.MockAPIServers do
  @moduledoc """
  Mock API servers for external enrichment services (Hunter.io, PDL, Lusha).
  Used in acceptance tests to simulate external API responses.
  """

  use Agent

  # Mock data for different companies
  @mock_company_data %{
    "salesforce.com" => %{
      company: %{
        name: "Salesforce",
        domain: "salesforce.com",
        industry: "Software",
        size: "10000+",
        revenue: "$31.35B",
        location: "San Francisco, CA",
        fortune_rank: 136
      },
      candidates: [
        %{
          name: "John Smith",
          title: "Enterprise Sales Director",
          email: "j.smith@salesforce.com",
          department: "Sales",
          seniority: "Director",
          linkedin: "linkedin.com/in/johnsmith"
        },
        %{
          name: "Sarah Johnson",
          title: "VP of Sales",
          email: "s.johnson@salesforce.com",
          department: "Sales",
          seniority: "VP",
          linkedin: "linkedin.com/in/sarahjohnson"
        },
        %{
          name: "Michael Brown",
          title: "Account Executive",
          email: "m.brown@salesforce.com",
          department: "Sales",
          seniority: "Individual Contributor",
          linkedin: "linkedin.com/in/michaelbrown"
        }
      ]
    },
    "microsoft.com" => %{
      company: %{
        name: "Microsoft",
        domain: "microsoft.com",
        industry: "Technology",
        size: "10000+",
        revenue: "$211.91B",
        location: "Redmond, WA",
        fortune_rank: 14
      },
      candidates: [
        %{
          name: "Alice Cooper",
          title: "Engineering Manager",
          email: "a.cooper@microsoft.com",
          department: "Engineering",
          seniority: "Manager",
          linkedin: "linkedin.com/in/alicecooper"
        }
      ]
    },
    "google.com" => %{
      company: %{
        name: "Google",
        domain: "google.com",
        industry: "Technology",
        size: "10000+",
        revenue: "$282.83B",
        location: "Mountain View, CA",
        fortune_rank: 8
      },
      candidates: [
        %{
          name: "Bob Wilson",
          title: "Product Manager",
          email: "b.wilson@google.com",
          department: "Product",
          seniority: "Manager",
          linkedin: "linkedin.com/in/bobwilson"
        }
      ]
    },
    "unknown-startup.com" => %{
      company: nil,
      candidates: []
    }
  }

  def start_link(_opts) do
    Agent.start_link(fn -> %{servers: %{}} end, name: __MODULE__)
  end

  def start_hunter do
    # For now, return a mock port - actual HTTP server setup would require more configuration
    port = 8001
    {:ok, port}
  end

  def start_pdl do
    # For now, return a mock port - actual HTTP server setup would require more configuration
    port = 8002
    {:ok, port}
  end

  def start_lusha do
    # For now, return a mock port - actual HTTP server setup would require more configuration
    port = 8003
    {:ok, port}
  end

  def stop(_service) do
    # Simplified version - no actual server to stop
    :ok
  end

  # Removed unused function - get_free_port

  # Hunter.io Mock API
  defmodule HunterPlug do
    use Plug.Router

    plug :match
    plug Plug.Parsers, parsers: [:json], json_decoder: Jason
    plug :dispatch

    get "/v2/domain-search" do
      domain = conn.query_params["domain"]
      data = PrismaticVisitorIntelligence.MockAPIServers.get_mock_data(domain)

      response = case data.company do
        nil ->
          %{
            data: %{
              domain: domain,
              organization: nil,
              emails: []
            },
            meta: %{
              results: 0
            }
          }

        company ->
          %{
            data: %{
              domain: domain,
              organization: company.name,
              emails: Enum.map(data.candidates, fn candidate ->
                %{
                  value: candidate.email,
                  type: "personal",
                  confidence: 95,
                  first_name: String.split(candidate.name, " ") |> List.first(),
                  last_name: String.split(candidate.name, " ") |> List.last(),
                  position: candidate.title,
                  department: candidate.department
                }
              end)
            },
            meta: %{
              results: length(data.candidates)
            }
          }
      end

      conn
      |> put_resp_content_type("application/json")
      |> send_resp(200, Jason.encode!(response))
    end

    match _ do
      send_resp(conn, 404, "Not Found")
    end
  end

  # PDL Mock API
  defmodule PDLPlug do
    use Plug.Router

    plug :match
    plug Plug.Parsers, parsers: [:json], json_decoder: Jason
    plug :dispatch

    post "/v5/company/enrich" do
      %{"domain" => domain} = conn.body_params
      data = PrismaticVisitorIntelligence.MockAPIServers.get_mock_data(domain)

      response = case data.company do
        nil ->
          %{
            status: 404,
            message: "No company found"
          }

        company ->
          %{
            status: 200,
            likelihood: 1.0,
            data: %{
              name: company.name,
              website: "https://#{domain}",
              industry: company.industry,
              employee_count: company.size,
              estimated_revenue: company.revenue,
              location: %{
                name: company.location
              },
              linkedin_url: "linkedin.com/company/#{String.downcase(company.name)}"
            }
          }
      end

      conn
      |> put_resp_content_type("application/json")
      |> send_resp(200, Jason.encode!(response))
    end

    post "/v5/person/search" do
      %{"company_domain" => domain} = conn.body_params
      data = PrismaticVisitorIntelligence.MockAPIServers.get_mock_data(domain)

      response = %{
        status: 200,
        data: Enum.map(data.candidates || [], fn candidate ->
          %{
            full_name: candidate.name,
            job_title: candidate.title,
            work_email: candidate.email,
            job_title_role: candidate.department,
            job_seniority: candidate.seniority,
            linkedin_url: candidate.linkedin
          }
        end),
        total: length(data.candidates || [])
      }

      conn
      |> put_resp_content_type("application/json")
      |> send_resp(200, Jason.encode!(response))
    end

    match _ do
      send_resp(conn, 404, "Not Found")
    end
  end

  # Lusha Mock API
  defmodule LushaPlug do
    use Plug.Router

    plug :match
    plug Plug.Parsers, parsers: [:json], json_decoder: Jason
    plug :dispatch

    get "/v2/company" do
      domain = conn.query_params["domain"]
      data = PrismaticVisitorIntelligence.MockAPIServers.get_mock_data(domain)

      response = case data.company do
        nil ->
          %{
            success: false,
            error: "Company not found"
          }

        company ->
          %{
            success: true,
            data: %{
              company: %{
                name: company.name,
                domain: domain,
                industry: company.industry,
                employee_count: company.size,
                annual_revenue: company.revenue,
                headquarters: company.location
              },
              contacts: Enum.map(data.candidates, fn candidate ->
                %{
                  full_name: candidate.name,
                  title: candidate.title,
                  email: %{
                    email: candidate.email,
                    status: "valid"
                  },
                  department: candidate.department,
                  seniority: candidate.seniority,
                  linkedin: %{
                    url: candidate.linkedin
                  }
                }
              end)
            }
          }
      end

      conn
      |> put_resp_content_type("application/json")
      |> send_resp(200, Jason.encode!(response))
    end

    match _ do
      send_resp(conn, 404, "Not Found")
    end
  end

  def get_mock_data(domain) do
    Map.get(@mock_company_data, domain, %{company: nil, candidates: []})
  end

  # Control test data responses
  def set_mock_response(domain, response_data) do
    Agent.update(__MODULE__, fn state ->
      put_in(state, [:mock_data, domain], response_data)
    end)
  end

  def set_response_delay(service, delay_ms) do
    Agent.update(__MODULE__, fn state ->
      put_in(state, [:delays, service], delay_ms)
    end)
  end

  def simulate_failure(service, error_type \\ :timeout) do
    Agent.update(__MODULE__, fn state ->
      put_in(state, [:failures, service], error_type)
    end)
  end
end