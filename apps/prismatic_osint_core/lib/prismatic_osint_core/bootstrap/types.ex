defmodule PrismaticOsintCore.Bootstrap.Types do
  @moduledoc """
  Type definitions for the OSINT tools bootstrap system.

  Provides structured types for tool definitions, installation results,
  and platform detection.
  """

  @type os :: :darwin | :linux | :windows | :unknown
  @type arch :: :amd64 | :arm64 | :x86 | :unknown
  @type platform :: {os(), arch()}

  @type install_method ::
          :github_release
          | :github_release_zip
          | :github_release_binary
          | :go_install
          | :pip_install
          | :brew_install
          | :apt_install
          | :manual
          | :system

  @type tool_category ::
          :core_reality
          | :infrastructure
          | :identity
          | :artifacts
          | :noisy_collectors
          | :glue

  @type tool_status ::
          :installed
          | :skipped
          | :failed
          | :manual_required
          | :unavailable

  @type tool_definition :: %{
          required(:name) => String.t(),
          required(:version) => String.t(),
          required(:binary_name) => String.t(),
          required(:category) => tool_category(),
          required(:install_method) => install_method(),
          optional(:repo) => String.t(),
          optional(:asset_pattern) => String.t(),
          optional(:platforms) => [os()],
          optional(:dependencies) => [String.t()],
          optional(:hint) => String.t(),
          optional(:archive_type) => :zip | :tar_gz | :binary,
          optional(:binary_path_in_archive) => String.t()
        }

  @type install_result :: %{
          tool: String.t(),
          status: tool_status(),
          version: String.t() | nil,
          path: String.t() | nil,
          message: String.t(),
          duration_ms: non_neg_integer()
        }

  @type bootstrap_summary :: %{
          installed: non_neg_integer(),
          skipped: non_neg_integer(),
          failed: non_neg_integer(),
          manual_required: non_neg_integer(),
          total_duration_ms: non_neg_integer(),
          results: [install_result()]
        }

  # Guards
  defguard is_valid_os(os) when os in [:darwin, :linux, :windows]
  defguard is_valid_arch(arch) when arch in [:amd64, :arm64, :x86]
end
