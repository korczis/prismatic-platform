defmodule SparklineWeb.DevUIController do
  @moduledoc """
  DEV-ONLY UI playground controller for testing layouts with mock data.

  PURPOSE: Layout/spacing/typography tuning ONLY
  - NO authentication required
  - NO database calls
  - NO shared business logic
  - Hardcoded mock data only

  This controller is for development use only and should NOT be deployed to production.
  """

  use SparklineWeb, :controller

  if Application.compile_env(:sparkline, :dev_routes) do
    @doc """
    Landing page UI playground with mock feature lists and pricing
    """
    def landing(conn, _params) do
      mock_features = [
        %{
          icon: "hero-rocket-launch",
          title: "Lightning Fast",
          description: "Analyze images in seconds with our cutting-edge vision AI"
        },
        %{
          icon: "hero-shield-check",
          title: "Secure & Private",
          description: "Your data is encrypted and never stored permanently"
        },
        %{
          icon: "hero-chart-bar",
          title: "Detailed Insights",
          description: "Get comprehensive analysis with actionable recommendations"
        }
      ]

      mock_pricing = [
        %{
          name: "Starter",
          price: "$9",
          period: "per month",
          features: ["100 analyses/month", "Basic support", "Standard processing"],
          cta: "Start Free Trial"
        },
        %{
          name: "Professional",
          price: "$29",
          period: "per month",
          features: ["1,000 analyses/month", "Priority support", "Fast processing", "API access"],
          cta: "Get Started",
          popular: true
        },
        %{
          name: "Enterprise",
          price: "Custom",
          period: "contact us",
          features: [
            "Unlimited analyses",
            "Dedicated support",
            "Custom integration",
            "SLA guarantee"
          ],
          cta: "Contact Sales"
        }
      ]

      mock_testimonials = [
        %{
          author: "Jane Developer",
          role: "CTO at TechCorp",
          content:
            "Sparkline has revolutionized our image analysis workflow. The accuracy is incredible!",
          rating: 5
        },
        %{
          author: "Bob Designer",
          role: "Creative Director",
          content:
            "The insights we get from Sparkline help us make better design decisions every day.",
          rating: 5
        }
      ]

      render(conn, :landing,
        features: mock_features,
        pricing: mock_pricing,
        testimonials: mock_testimonials,
        layout: {SparklineWeb.Layouts, :root}
      )
    end

    @doc """
    Auth page UI playground with login/signup forms
    """
    def auth(conn, params) do
      mock_form_data = %{
        email: "",
        password: "",
        remember_me: false,
        errors: %{}
      }

      mock_oauth_providers = [
        %{name: "Google", icon: "google", enabled: true},
        %{name: "GitHub", icon: "github", enabled: false},
        %{name: "Twitter", icon: "twitter", enabled: false}
      ]

      render(conn, :auth,
        form_data: mock_form_data,
        oauth_providers: mock_oauth_providers,
        mode: params["mode"] || "login",
        layout: {SparklineWeb.Layouts, :root}
      )
    end

    @doc """
    App dashboard UI playground with sidebar navigation
    """
    def app(conn, _params) do
      mock_user = %{
        name: "Demo User",
        email: "demo@sparkline.ai",
        avatar: "https://ui-avatars.com/api/?name=Demo+User&background=6366f1&color=fff",
        plan: "Professional"
      }

      mock_stats = [
        %{label: "Total Analyses", value: "1,234", change: "+12%", trend: :up},
        %{label: "This Month", value: "89", change: "+23%", trend: :up},
        %{label: "Success Rate", value: "98.5%", change: "+2%", trend: :up},
        %{label: "Avg Response Time", value: "1.2s", change: "-15%", trend: :down}
      ]

      mock_recent_analyses = [
        %{
          id: "1",
          image: "sample-1.jpg",
          timestamp: "2 minutes ago",
          verdict: "pass",
          confidence: 0.95,
          tags: ["ui", "landing", "responsive"]
        },
        %{
          id: "2",
          image: "sample-2.jpg",
          timestamp: "1 hour ago",
          verdict: "warning",
          confidence: 0.72,
          tags: ["dashboard", "charts"]
        },
        %{
          id: "3",
          image: "sample-3.jpg",
          timestamp: "3 hours ago",
          verdict: "fail",
          confidence: 0.45,
          tags: ["form", "validation", "error"]
        }
      ]

      mock_navigation = [
        %{label: "Dashboard", icon: "hero-home", path: "/app", active: true},
        %{label: "Analyses", icon: "hero-photo", path: "/app/analyses", active: false},
        %{label: "Usage", icon: "hero-chart-bar", path: "/app/usage", active: false},
        %{label: "Settings", icon: "hero-cog-6-tooth", path: "/app/settings", active: false}
      ]

      render(conn, :app,
        user: mock_user,
        stats: mock_stats,
        recent_analyses: mock_recent_analyses,
        navigation: mock_navigation,
        layout: {SparklineWeb.Layouts, :app}
      )
    end

    @doc """
    Analyze results UI playground with different verdict states
    """
    def analyze(conn, params) do
      mock_mode = params["mock"] || "1"

      mock_result =
        case mock_mode do
          "1" -> generate_pass_result()
          "2" -> generate_warning_result()
          "3" -> generate_fail_result()
          _ -> generate_pass_result()
        end

      render(conn, :analyze,
        result: mock_result,
        layout: {SparklineWeb.Layouts, :app}
      )
    end

    @doc """
    Alternative landing page with full Prismatic components
    """
    def landing_alt(conn, _params) do
      mock_features = [
        %{
          icon: "hero-rocket-launch",
          title: "Lightning Fast",
          description: "Analyze images in seconds with our cutting-edge vision AI"
        },
        %{
          icon: "hero-shield-check",
          title: "Secure & Private",
          description: "Your data is encrypted and never stored permanently"
        },
        %{
          icon: "hero-chart-bar",
          title: "Detailed Insights",
          description: "Get comprehensive analysis with actionable recommendations"
        }
      ]

      mock_pricing = [
        %{
          name: "Starter",
          price: "$9",
          period: "per month",
          features: ["100 analyses/month", "Basic support", "Standard processing"],
          cta: "Start Free Trial"
        },
        %{
          name: "Professional",
          price: "$29",
          period: "per month",
          features: ["1,000 analyses/month", "Priority support", "Fast processing", "API access"],
          cta: "Get Started",
          popular: true
        },
        %{
          name: "Enterprise",
          price: "Custom",
          period: "contact us",
          features: [
            "Unlimited analyses",
            "Dedicated support",
            "Custom integration",
            "SLA guarantee"
          ],
          cta: "Contact Sales"
        }
      ]

      mock_testimonials = [
        %{
          author: "Jane Developer",
          role: "CTO at TechCorp",
          content:
            "Sparkline has revolutionized our image analysis workflow. The accuracy is incredible!",
          rating: 5
        },
        %{
          author: "Bob Designer",
          role: "Creative Director",
          content:
            "The insights we get from Sparkline help us make better design decisions every day.",
          rating: 5
        }
      ]

      render(conn, :landing_alt,
        features: mock_features,
        pricing: mock_pricing,
        testimonials: mock_testimonials,
        layout: {SparklineWeb.Layouts, :root}
      )
    end

    @doc """
    Components showcase UI playground demonstrating all Prismatic components
    """
    def components(conn, _params) do
      render(conn, :components,
        page_title: "Components - Prismatic Showcase",
        layout: {SparklineWeb.Layouts, :root}
      )
    end

    # Private helper functions for generating mock data

    defp generate_pass_result do
      %{
        verdict: "pass",
        confidence: 0.95,
        image_url: "https://via.placeholder.com/800x600/10b981/ffffff?text=PASS",
        timestamp: DateTime.utc_now(),
        analysis: %{
          summary: "The UI design meets all accessibility and usability standards",
          strengths: [
            "Clear visual hierarchy",
            "Proper contrast ratios",
            "Responsive layout",
            "Intuitive navigation"
          ],
          recommendations: [
            "Consider adding more whitespace between sections",
            "Optimize image loading for better performance"
          ]
        },
        metrics: %{
          accessibility_score: 98,
          performance_score: 92,
          seo_score: 95,
          best_practices: 94
        },
        tags: ["accessible", "responsive", "clean-design", "user-friendly"]
      }
    end

    defp generate_warning_result do
      %{
        verdict: "warning",
        confidence: 0.72,
        image_url: "https://via.placeholder.com/800x600/f59e0b/ffffff?text=WARNING",
        timestamp: DateTime.utc_now(),
        analysis: %{
          summary: "The UI design has some issues that should be addressed",
          strengths: [
            "Good color scheme",
            "Clear call-to-action buttons"
          ],
          warnings: [
            "Some text may be hard to read on mobile devices",
            "Form validation messages are not clear",
            "Missing alt text on several images"
          ],
          recommendations: [
            "Increase font size for mobile views",
            "Add descriptive error messages",
            "Ensure all images have proper alt text"
          ]
        },
        metrics: %{
          accessibility_score: 75,
          performance_score: 68,
          seo_score: 70,
          best_practices: 72
        },
        tags: ["needs-improvement", "accessibility-issues", "mobile-optimization"]
      }
    end

    defp generate_fail_result do
      %{
        verdict: "fail",
        confidence: 0.45,
        image_url: "https://via.placeholder.com/800x600/ef4444/ffffff?text=FAIL",
        timestamp: DateTime.utc_now(),
        analysis: %{
          summary: "The UI design has critical issues that need immediate attention",
          issues: [
            "Poor color contrast making text unreadable",
            "Navigation is confusing and inconsistent",
            "Multiple broken links detected",
            "Forms are not accessible to screen readers",
            "Page loads extremely slowly"
          ],
          critical_fixes: [
            "Fix color contrast to meet WCAG standards",
            "Redesign navigation structure",
            "Fix all broken links",
            "Add proper ARIA labels to forms",
            "Optimize images and reduce JavaScript bundle size"
          ]
        },
        metrics: %{
          accessibility_score: 35,
          performance_score: 28,
          seo_score: 40,
          best_practices: 31
        },
        tags: ["critical-issues", "inaccessible", "poor-performance", "urgent-fix"]
      }
    end
  else
    # Production mode - these routes don't exist
    def landing(conn, _params), do: redirect_to_prod(conn)
    def landing_alt(conn, _params), do: redirect_to_prod(conn)
    def auth(conn, _params), do: redirect_to_prod(conn)
    def app(conn, _params), do: redirect_to_prod(conn)
    def analyze(conn, _params), do: redirect_to_prod(conn)
    def components(conn, _params), do: redirect_to_prod(conn)

    defp redirect_to_prod(conn) do
      conn
      |> put_status(:not_found)
      |> text("Not available in production")
    end
  end
end
