defmodule PrismaticFlatzone.Client do
  @moduledoc """
  GraphQL query builder + response parser pro Flat Zone API.

  Query strings jsou hardcoded module attributes podle dodavatelské
  dokumentace (mail Vít Soural, FLAT ZONE s.r.o., 2026-04-15). Nepoužívá se
  build-time SDL generation — schema je dle dodavatele "interní bez SLA",
  proto parsujeme defenzivně přes `Map.get/3` s fallback hodnotami.

  ## Bezpečnostní poznámka

  `runReport` mutation NENÍ exponovaná z této vrstvy záměrně — přístup je
  read-only, reporty se spouštějí ručně v UI Studia. Tím odpovídáme
  dohodě s dodavatelem (interní API, naše strana zajišťuje stabilitu).
  """

  alias PrismaticFlatzone.Client.HttpBehaviour

  @report_structure_query """
  query ReportStructure($id: ID!) {
    report(id: $id) {
      id
      name
      template {
        reportListItem {
          component { id description type data { properties } }
        }
        dashboardTabs {
          id
          headline {
            component { id description type data { properties } }
          }
          sections {
            components { id description type data { properties } }
          }
        }
      }
    }
  }
  """

  @report_results_query """
  query ReportResults($id: ID!, $componentIds: [ID!]) {
    report(id: $id) {
      id
      lastRun {
        runId
        status
        dateStarted
        dateFinished
        results(componentIds: $componentIds) {
          __typename
          ... on ReportComponentInvariantResults {
            componentId
            dataUrl
            dataLimit
          }
          ... on ReportComponentVariantResults {
            componentId
            variants {
              params { currency fx }
              dataUrl
            }
            dataLimit
          }
        }
      }
    }
  }
  """

  @login_mutation """
  mutation Login($usernameOrEmail: String!, $password: String!) {
    login(usernameOrEmail: $usernameOrEmail, password: $password) {
      token
      refreshToken
    }
  }
  """

  @refresh_token_mutation """
  mutation RefreshAuthToken($refreshToken: String!) {
    refreshAuthToken(refreshToken: $refreshToken) {
      token
      refreshToken
    }
  }
  """

  @doc "Vrátí strukturu reportu (template + komponenty)."
  @spec fetch_structure(String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def fetch_structure(report_id, opts \\ []) when is_binary(report_id) do
    case HttpBehaviour.impl().post_graphql(@report_structure_query, %{"id" => report_id}, opts) do
      {:ok, %{"report" => nil}} -> {:error, :report_not_found}
      {:ok, %{"report" => report}} -> {:ok, parse_structure(report)}
      {:error, _} = error -> error
    end
  end

  @doc """
  Vrátí výsledky posledního běhu reportu pro zadané komponenty.

  Pokud `component_ids` je `nil` nebo prázdný seznam, dodavatelské API
  vrátí výsledky pro všechny komponenty (chování dle docs).
  """
  @spec fetch_results(String.t(), [String.t()] | nil, keyword()) ::
          {:ok, map()} | {:error, term()}
  def fetch_results(report_id, component_ids \\ nil, opts \\ []) when is_binary(report_id) do
    variables =
      %{"id" => report_id}
      |> maybe_put_component_ids(component_ids)

    case HttpBehaviour.impl().post_graphql(@report_results_query, variables, opts) do
      {:ok, %{"report" => nil}} -> {:error, :report_not_found}
      {:ok, %{"report" => report}} -> {:ok, parse_results(report)}
      {:error, _} = error -> error
    end
  end

  @doc """
  Login mutation — vrací `{:ok, %{token: ..., refresh_token: ...}}`.

  Token a refresh_token mohou být `nil` (server může vrátit nulové hodnoty
  při chybě bez GraphQL errors[] — ošetřeno v `parse_auth_payload/1`).
  """
  @spec login(String.t(), String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def login(username_or_email, password, opts \\ []) do
    variables = %{"usernameOrEmail" => username_or_email, "password" => password}

    case HttpBehaviour.impl().post_graphql(@login_mutation, variables, opts) do
      {:ok, %{"login" => payload}} -> parse_auth_payload(payload)
      {:error, _} = error -> error
    end
  end

  @doc "Obnoví JWT pomocí refresh tokenu."
  @spec refresh_token(String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def refresh_token(refresh_token, opts \\ []) when is_binary(refresh_token) do
    variables = %{"refreshToken" => refresh_token}

    case HttpBehaviour.impl().post_graphql(@refresh_token_mutation, variables, opts) do
      {:ok, %{"refreshAuthToken" => payload}} -> parse_auth_payload(payload)
      {:error, _} = error -> error
    end
  end

  defp maybe_put_component_ids(vars, nil), do: vars
  defp maybe_put_component_ids(vars, []), do: vars

  defp maybe_put_component_ids(vars, ids) when is_list(ids),
    do: Map.put(vars, "componentIds", ids)

  defp parse_structure(report) do
    %{
      id: Map.get(report, "id"),
      name: Map.get(report, "name"),
      template: parse_template(Map.get(report, "template", %{}))
    }
  end

  defp parse_template(template) do
    %{
      report_list_item: get_in(template, ["reportListItem", "component"]) |> parse_component(),
      dashboard_tabs:
        template
        |> Map.get("dashboardTabs", [])
        |> List.wrap()
        |> Enum.map(&parse_tab/1)
    }
  end

  defp parse_tab(tab) do
    %{
      id: Map.get(tab, "id"),
      headline: get_in(tab, ["headline", "component"]) |> parse_component(),
      sections:
        tab
        |> Map.get("sections", [])
        |> List.wrap()
        |> Enum.map(&parse_section/1)
    }
  end

  defp parse_section(section) do
    %{
      components:
        section
        |> Map.get("components", [])
        |> List.wrap()
        |> Enum.map(&parse_component/1)
    }
  end

  defp parse_component(nil), do: nil

  defp parse_component(component) do
    %{
      id: Map.get(component, "id"),
      description: Map.get(component, "description"),
      type: Map.get(component, "type"),
      properties: get_in(component, ["data", "properties"])
    }
  end

  defp parse_results(report) do
    last_run = Map.get(report, "lastRun") || %{}

    %{
      report_id: Map.get(report, "id"),
      run_id: Map.get(last_run, "runId"),
      status: Map.get(last_run, "status"),
      date_started: Map.get(last_run, "dateStarted"),
      date_finished: Map.get(last_run, "dateFinished"),
      results:
        last_run
        |> Map.get("results", [])
        |> List.wrap()
        |> Enum.map(&parse_component_result/1)
    }
  end

  defp parse_component_result(%{"__typename" => "ReportComponentInvariantResults"} = res) do
    %{
      kind: :invariant,
      component_id: Map.get(res, "componentId"),
      data_url: Map.get(res, "dataUrl"),
      data_limit: Map.get(res, "dataLimit")
    }
  end

  defp parse_component_result(%{"__typename" => "ReportComponentVariantResults"} = res) do
    %{
      kind: :variant,
      component_id: Map.get(res, "componentId"),
      data_limit: Map.get(res, "dataLimit"),
      variants:
        res
        |> Map.get("variants", [])
        |> List.wrap()
        |> Enum.map(&parse_variant/1)
    }
  end

  defp parse_component_result(other) do
    %{kind: :unknown, raw: other}
  end

  defp parse_variant(variant) do
    params = Map.get(variant, "params") || %{}

    %{
      currency: Map.get(params, "currency"),
      fx: Map.get(params, "fx"),
      data_url: Map.get(variant, "dataUrl")
    }
  end

  defp parse_auth_payload(%{"token" => token, "refreshToken" => refresh}) do
    {:ok, %{token: token, refresh_token: refresh}}
  end

  defp parse_auth_payload(other) do
    {:error, {:invalid_auth_payload, other}}
  end
end
