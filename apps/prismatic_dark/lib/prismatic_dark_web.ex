defmodule PrismaticDarkWeb do
  @moduledoc """
  Phoenix Web Interface for PrismaticDark Educational Simulations.

  This module provides the Phoenix web interface for educational surveillance
  simulations with comprehensive ethical safeguards and interactive learning.

  **EDUCATIONAL PURPOSE ONLY**

  All interfaces are designed for learning about surveillance techniques and
  their privacy implications using 100% synthetic data with clear ethical
  context and educational guidance.

  ## Features

  - **Interactive Educational Dashboards**: Real-time simulation monitoring
  - **Scenario Builder**: Custom educational experience creation
  - **Learning Progress Tracking**: Educational assessment and progress
  - **Ethical Compliance Monitoring**: Real-time constraint validation
  - **Synthetic Data Visualization**: Interactive analysis of synthetic datasets
  - **Educational Resource Library**: Learning materials and tutorials

  ## Safety Features

  - All data clearly marked as `[SYNTHETIC-EDUCATIONAL-DATA]`
  - Educational context provided for every technique
  - Real-time ethical constraint monitoring
  - Comprehensive audit logging of all activities
  - Privacy implications education for each simulation

  ## Educational Objectives

  - Understanding modern surveillance techniques
  - Privacy implications awareness
  - Countermeasure development knowledge
  - Ethical considerations in intelligence gathering
  - Technical protection method education
  """

  def router do
    quote do
      use Phoenix.Router, helpers: false
      import Plug.Conn
      import Phoenix.Controller
      import Phoenix.LiveView.Router
    end
  end

  def channel do
    quote do
      use Phoenix.Channel
      use Gettext, backend: PrismaticDarkWeb.Gettext
    end
  end

  def controller do
    quote do
      use Phoenix.Controller,
        formats: [:html, :json],
        layouts: [html: PrismaticDarkWeb.Layouts]

      import Plug.Conn
      use Gettext, backend: PrismaticDarkWeb.Gettext

      unquote(verified_routes())
    end
  end

  def live_view do
    quote do
      use Phoenix.LiveView,
        layout: {PrismaticDarkWeb.Layouts, :app}

      unquote(html_helpers())
    end
  end

  def live_component do
    quote do
      use Phoenix.LiveComponent

      unquote(html_helpers())
    end
  end

  def html do
    quote do
      use Phoenix.Component

      import Phoenix.Controller,
        only: [get_csrf_token: 0, view_module: 1, view_template: 1]

      unquote(html_helpers())
    end
  end

  defp html_helpers do
    quote do
      use PhoenixHTMLHelpers

      import Phoenix.LiveView.Helpers
      import PrismaticDarkWeb.CoreComponents
      use Gettext, backend: PrismaticDarkWeb.Gettext

      unquote(verified_routes())
    end
  end

  def static_paths, do: ~w(assets fonts images favicon.ico robots.txt)

  def verified_routes do
    quote do
      use Phoenix.VerifiedRoutes,
        endpoint: PrismaticDarkWeb.Endpoint,
        router: PrismaticDarkWeb.Router,
        statics: PrismaticDarkWeb.static_paths()
    end
  end

  @doc """
  When used, dispatch to the appropriate controller/view/etc.
  """
  defmacro __using__(which) when is_atom(which) do
    apply(__MODULE__, which, [])
  end
end
