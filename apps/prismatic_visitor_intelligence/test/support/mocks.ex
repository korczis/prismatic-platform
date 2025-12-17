defmodule PrismaticVisitorIntelligence.TestMocks do
  @moduledoc """
  Mock module definitions for testing using Mox.
  Defines all mock modules used in Visitor Intelligence tests.
  """

  # First define the behaviour modules, then create the mocks after module compilation

  def define_mocks do
    # Only define mocks if Mox is available
    if Code.ensure_loaded?(Mox) do
      # External API Mocks
      Mox.defmock(HunterMock, for: PrismaticVisitorIntelligence.Clients.HunterBehaviour)
      Mox.defmock(PeopleDataLabsMock, for: PrismaticVisitorIntelligence.Clients.PeopleDataLabsBehaviour)
      Mox.defmock(LushaMock, for: PrismaticVisitorIntelligence.Clients.LushaBehaviour)
      Mox.defmock(ClearbitMock, for: PrismaticVisitorIntelligence.Clients.ClearbitBehaviour)
      Mox.defmock(FullContactMock, for: PrismaticVisitorIntelligence.Clients.FullContactBehaviour)
      Mox.defmock(IPIntelligenceMock, for: PrismaticVisitorIntelligence.Enrichment.IPIntelligenceBehaviour)

      # Internal Service Mocks
      Mox.defmock(AIServiceMock, for: PrismaticVisitorIntelligence.Pipeline.AIServiceBehaviour)
      Mox.defmock(BroadwayMock, for: PrismaticVisitorIntelligence.Pipeline.BroadwayBehaviour)
      Mox.defmock(VisitorContextMock, for: PrismaticVisitorIntelligence.ContextBehaviour)

      # Web/API Mocks
      Mox.defmock(AuthMock, for: PrismaticWeb.AuthBehaviour)
      Mox.defmock(QuotaMock, for: PrismaticWeb.QuotaBehaviour)
    end
  end

  @doc """
  Sets up common mock expectations that are used across many tests.
  Call this in your test setup to configure default mock behaviors.
  """
  def setup_common_mocks(_context \\ %{}) do
    if Code.ensure_loaded?(Mox) do
      import Mox

      # Set default mock behaviors that allow tests to run without explicit expects

      # Allow Hunter mock to return not found by default
      if Code.ensure_loaded?(HunterMock) do
        stub(HunterMock, :email_finder, fn _email ->
          {:error, "Not found"}
        end)

        stub(HunterMock, :domain_search, fn _domain ->
          {:ok, %{domain: "example.com", emails: []}}
        end)
      end

      # Allow PDL mock to return no results by default
      if Code.ensure_loaded?(PeopleDataLabsMock) do
        stub(PeopleDataLabsMock, :person_lookup, fn _email ->
          {:error, "No match"}
        end)
      end

      # Allow Lusha mock to return not found by default
      if Code.ensure_loaded?(LushaMock) do
        stub(LushaMock, :person_search, fn _email ->
          {:error, "Person not found"}
        end)
      end

      # Allow Clearbit mock to return basic company data
      if Code.ensure_loaded?(ClearbitMock) do
        stub(ClearbitMock, :company_lookup, fn domain ->
          {:ok, %{
            name: "Company",
            domain: domain,
            industry: "Technology"
          }}
        end)
      end

      # Allow IP Intelligence to return non-business IP by default
      if Code.ensure_loaded?(IPIntelligenceMock) do
        stub(IPIntelligenceMock, :lookup, fn _ip ->
          {:ok, %{
            org: "ISP",
            isp: true,
            business: false
          }}
        end)
      end

      # Allow AI Service to return basic inference
      if Code.ensure_loaded?(AIServiceMock) do
        stub(AIServiceMock, :infer_role, fn _data ->
          {:ok, %{
            role: "Visitor",
            confidence: 0.5,
            reasoning: %{}
          }}
        end)
      end

      # Allow Broadway to process events
      if Code.ensure_loaded?(BroadwayMock) do
        stub(BroadwayMock, :process_event, fn _event ->
          {:ok, :processed}
        end)

        stub(BroadwayMock, :process_batch, fn _batch ->
          {:ok, :batch_processed}
        end)
      end

      # Allow Auth to validate API keys
      if Code.ensure_loaded?(AuthMock) do
        stub(AuthMock, :validate_api_key, fn _key ->
          {:ok, %{account_id: "test_account", permissions: [:read_visitors]}}
        end)
      end

      # Allow Quota checks to pass
      if Code.ensure_loaded?(QuotaMock) do
        stub(QuotaMock, :check_quota, fn _account_id ->
          {:ok, %{limit: 10000, used: 100, remaining: 9900}}
        end)
      end
    end

    :ok
  end

  @doc """
  Creates a mock supervisor for testing GenServer processes.
  """
  def create_test_supervisor do
    children = [
      {Task.Supervisor, name: PrismaticVisitorIntelligence.TaskSupervisor}
    ]

    Supervisor.start_link(children, strategy: :one_for_one, name: TestSupervisor)
  end
end

# Define behaviour modules that mocks implement first

defmodule PrismaticVisitorIntelligence.Clients.HunterBehaviour do
  @callback email_finder(String.t()) :: {:ok, map()} | {:error, term()}
  @callback domain_search(String.t()) :: {:ok, map()} | {:error, term()}
  @callback batch_email_finder(list(String.t())) :: {:ok, list(map())} | {:error, term()}
end

defmodule PrismaticVisitorIntelligence.Clients.PeopleDataLabsBehaviour do
  @callback person_lookup(String.t()) :: {:ok, map()} | {:error, term()}
  @callback batch_lookup(list(String.t())) :: {:ok, list(map())} | {:error, term()}
end

defmodule PrismaticVisitorIntelligence.Clients.LushaBehaviour do
  @callback person_search(String.t()) :: {:ok, map()} | {:error, term()}
  @callback company_search(String.t()) :: {:ok, map()} | {:error, term()}
end

defmodule PrismaticVisitorIntelligence.Clients.ClearbitBehaviour do
  @callback company_lookup(String.t()) :: {:ok, map()} | {:error, term()}
  @callback batch_lookup(list(String.t())) :: {:ok, list(map())} | {:error, term()}
end

defmodule PrismaticVisitorIntelligence.Clients.FullContactBehaviour do
  @callback company_lookup(String.t()) :: {:ok, map()} | {:error, term()}
  @callback person_lookup(String.t()) :: {:ok, map()} | {:error, term()}
end

defmodule PrismaticVisitorIntelligence.Enrichment.IPIntelligenceBehaviour do
  @callback lookup(String.t()) :: {:ok, map()} | {:error, term()}
  @callback batch_lookup(list(String.t())) :: {:ok, list(map())} | {:error, term()}
end

defmodule PrismaticVisitorIntelligence.Pipeline.AIServiceBehaviour do
  @callback infer_role(map()) :: {:ok, map()} | {:error, term()}
  @callback batch_infer_roles(list(map())) :: {:ok, list(map())} | {:error, term()}
end

defmodule PrismaticVisitorIntelligence.Pipeline.BroadwayBehaviour do
  @callback process_event(map()) :: {:ok, term()} | {:error, term()}
  @callback process_batch(list(map())) :: {:ok, term()} | {:error, term()}
  @callback process_identification(map()) :: {:ok, term()} | {:error, term()}
  @callback check_system_load() :: {:ok, float()} | {:high_load, float()}
end

defmodule PrismaticVisitorIntelligence.ContextBehaviour do
  @callback list_visitors(map()) :: {:ok, map()} | {:error, term()}
  @callback get_visitor(String.t()) :: {:ok, map()} | {:error, term()}
  @callback get_visitor_timeline(String.t()) :: {:ok, list(map())} | {:error, term()}
  @callback export_visitors(map()) :: {:ok, term()} | {:error, term()}
  @callback count_visitors(map()) :: integer()
  @callback get_visitor_stats(map()) :: {:ok, map()} | {:error, term()}
  @callback get_conversion_funnel(map()) :: {:ok, map()} | {:error, term()}
end

defmodule PrismaticWeb.AuthBehaviour do
  @callback validate_api_key(String.t()) :: {:ok, map()} | {:error, term()}
  @callback check_permissions(map(), list(atom())) :: :ok | {:error, :insufficient_permissions}
end

defmodule PrismaticWeb.QuotaBehaviour do
  @callback check_quota(String.t()) :: {:ok, map()} | {:error, atom(), map()}
  @callback increment_usage(String.t(), integer()) :: :ok
end

# Define all mocks after behaviours are compiled
PrismaticVisitorIntelligence.TestMocks.define_mocks()