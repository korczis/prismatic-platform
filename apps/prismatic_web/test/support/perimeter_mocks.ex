defmodule PrismaticWeb.Test.PerimeterBehaviour do
  @moduledoc """
  Behaviour for PrismaticPerimeter module functions.
  Used for Mox mocking in controller tests.
  """

  @type domain :: String.t()
  @type opts :: keyword()
  @type monitor_id :: String.t()
  @type snapshot_id :: String.t()
  @type assessment :: map()
  @type surface :: map()

  @callback discover(domain, opts) :: {:ok, surface} | {:error, term()}
  @callback security_rating(domain) :: {:ok, map()} | {:error, term()}
  @callback assess_risk(domain) :: {:ok, assessment} | {:error, term()}
  @callback assess_compliance(domain, [atom()], opts) :: {:ok, map()} | {:error, term()}
  @callback start_monitoring(domain, opts) :: {:ok, monitor_id} | {:error, term()}
  @callback stop_monitoring(monitor_id) :: :ok | {:error, term()}
  @callback get_monitoring_status(monitor_id) :: {:ok, map()} | {:error, term()}
end

defmodule PrismaticWeb.Test.ExposureAnalyzerBehaviour do
  @moduledoc """
  Behaviour for PrismaticPerimeter.Exposure.Analyzer module.
  """

  @callback analyze(String.t()) :: {:ok, map()} | {:error, term()}
end

defmodule PrismaticWeb.Test.CVEInferenceBehaviour do
  @moduledoc """
  Behaviour for PrismaticPerimeter.CVE.Inference module.
  """

  @callback infer(String.t()) :: {:ok, map()} | {:error, term()}
end

defmodule PrismaticWeb.Test.BreachDetectorBehaviour do
  @moduledoc """
  Behaviour for PrismaticPerimeter.Breach.Detector module.
  """

  @callback detect(String.t()) :: {:ok, map()} | {:error, term()}
end

defmodule PrismaticWeb.Test.RemediationRecommenderBehaviour do
  @moduledoc """
  Behaviour for PrismaticPerimeter.Remediation.Recommender module.
  """

  @callback recommend(String.t(), map(), keyword()) :: {:ok, list()} | {:error, term()}
end

defmodule PrismaticWeb.Test.AuditExporterBehaviour do
  @moduledoc """
  Behaviour for PrismaticPerimeter.Audit.Exporter module.
  """

  @callback export(String.t(), map(), keyword()) :: {:ok, map()} | {:error, term()}
  @callback create_snapshot(String.t(), map()) :: {:ok, map()} | {:error, term()}
  @callback replay(String.t()) :: {:ok, map()} | {:error, term()}
end
