defmodule PrismaticFlatzone.Client.HttpMock do
  @moduledoc """
  Deterministický mock GraphQL klient pro testy.

  Vrací fixtures z `PrismaticFlatzone.GraphqlFixtures` (test/support).
  Routes podle operationName extrahovaného z query stringu.

  Error injection přes process dictionary:

    * `:error` — všechny dotazy vrátí `{:error, :mock_error}`
    * `:unauthorized` — vrátí `{:error, :unauthorized}`
    * `:graphql_errors` — vrátí GraphQL error response
    * `:not_found` — `report` query vrátí `nil`
  """

  @behaviour PrismaticFlatzone.Client.HttpBehaviour

  @impl true
  @spec post_graphql(String.t(), map(), keyword()) :: {:ok, map()} | {:error, term()}
  def post_graphql(query, variables \\ %{}, _opts \\ []) do
    case Process.get(:flatzone_mock_mode) do
      :error ->
        {:error, :mock_error}

      :unauthorized ->
        {:error, :unauthorized}

      :graphql_errors ->
        {:error, {:graphql_errors, [%{"message" => "Permission denied", "path" => ["report"]}]}}

      _ ->
        route(extract_operation_name(query), variables)
    end
  end

  defp route("ReportStructure", %{"id" => id}) do
    {:ok,
     %{
       "report" => %{
         "id" => id,
         "name" => "Mock report #{id}",
         "template" => fixture_template()
       }
     }}
  end

  defp route("ReportResults", %{"id" => id} = vars) do
    component_ids = Map.get(vars, "componentIds", ["component-units-offered"])

    case Process.get(:flatzone_mock_mode) do
      :not_found ->
        {:ok, %{"report" => nil}}

      _ ->
        {:ok,
         %{
           "report" => %{
             "id" => id,
             "lastRun" => fixture_run(component_ids)
           }
         }}
    end
  end

  defp route("Login", %{"usernameOrEmail" => email, "password" => _pw}) do
    {:ok,
     %{
       "login" => %{
         "token" => "mock-jwt-for-#{email}",
         "refreshToken" => "mock-refresh-for-#{email}"
       }
     }}
  end

  defp route("RefreshAuthToken", %{"refreshToken" => _rt}) do
    {:ok,
     %{
       "refreshAuthToken" => %{
         "token" => "mock-jwt-refreshed",
         "refreshToken" => "mock-refresh-refreshed"
       }
     }}
  end

  defp route("HealthCheck", _vars) do
    {:ok, %{"__schema" => %{"queryType" => %{"name" => "Query"}}}}
  end

  defp route(name, _vars) do
    {:error, {:unknown_operation, name}}
  end

  defp fixture_template do
    %{
      "reportListItem" => %{
        "component" => %{
          "id" => "component-list-item",
          "description" => "Report list summary",
          "type" => "REPORT_LIST_ITEM",
          "data" => %{"properties" => %{}}
        }
      },
      "dashboardTabs" => [
        %{
          "id" => "tab-pricing",
          "headline" => %{
            "component" => %{
              "id" => "component-headline",
              "description" => "Pricing overview",
              "type" => "HEADLINE",
              "data" => %{"properties" => %{}}
            }
          },
          "sections" => [
            %{
              "components" => [
                %{
                  "id" => "component-units-offered",
                  "description" => "Currently offered units",
                  "type" => "TABLE",
                  "data" => %{"properties" => %{}}
                }
              ]
            }
          ]
        }
      ]
    }
  end

  defp fixture_run(component_ids) do
    results =
      Enum.map(component_ids, fn cid ->
        %{
          "__typename" => "ReportComponentInvariantResults",
          "componentId" => cid,
          "dataUrl" => "https://mock-cdn.flatzone.cz/data/#{cid}.json",
          "dataLimit" => 1000
        }
      end)

    %{
      "runId" => "run-mock-001",
      "status" => "SUCCEEDED",
      "dateStarted" => "2026-04-29T08:00:00Z",
      "dateFinished" => "2026-04-29T08:00:30Z",
      "results" => results
    }
  end

  defp extract_operation_name(query) do
    case Regex.run(~r/(?:query|mutation)\s+(\w+)/, query) do
      [_, name] -> name
      _ -> "anonymous"
    end
  end
end
