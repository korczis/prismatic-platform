defmodule PrismaticApi.AI.TutorialBuilder do
  @moduledoc """
  AI-powered tutorial generator for the Prismatic API.

  Automatically creates step-by-step tutorials, getting-started guides,
  and learning paths based on API capabilities and common use cases.

  ## Features

  - **Getting Started Guide**: Quick introduction to the API
  - **Use Case Tutorials**: Scenario-based learning paths
  - **Interactive Examples**: Copy-paste ready code samples
  - **Progressive Complexity**: From basics to advanced usage
  - **Multi-Language Support**: Examples in multiple languages

  ## Tutorial Types

  - Quick Start (5 minutes)
  - Authentication Guide
  - CRUD Operations
  - Search and Filtering
  - Pagination and Batch Operations
  - Error Handling
  - Webhooks and Events
  - Rate Limiting and Best Practices
  """

  alias PrismaticApi.AI.ExampleGenerator
  alias PrismaticApi.Discovery.Registry

  @type tutorial_type ::
          :quick_start
          | :authentication
          | :crud_operations
          | :search_and_filter
          | :pagination
          | :error_handling
          | :best_practices

  @type tutorial :: %{
          type: tutorial_type(),
          title: String.t(),
          description: String.t(),
          estimated_time: String.t(),
          prerequisites: [String.t()],
          sections: [tutorial_section()],
          next_steps: [String.t()]
        }

  @type tutorial_section :: %{
          title: String.t(),
          content: String.t(),
          code_examples: [code_example()],
          tips: [String.t()]
        }

  @type code_example :: %{
          language: String.t(),
          code: String.t(),
          description: String.t()
        }

  # Public API

  @doc """
  Builds a complete getting started guide.
  """
  @spec build_getting_started() :: tutorial()
  def build_getting_started do
    %{
      type: :quick_start,
      title: "Getting Started with the Prismatic API",
      description: "Learn how to make your first API calls in under 5 minutes",
      estimated_time: "5 minutes",
      prerequisites: [
        "An API key (obtain from the dashboard)",
        "A REST client (curl, Postman, or your preferred HTTP library)"
      ],
      sections: [
        build_intro_section(),
        build_auth_section(),
        build_first_call_section(),
        build_response_section(),
        build_next_steps_section()
      ],
      next_steps: [
        "Explore the API reference documentation",
        "Learn about error handling",
        "Set up webhooks for real-time events"
      ]
    }
  end

  @doc """
  Builds a tutorial for a specific type.
  """
  @spec build(tutorial_type()) :: tutorial()
  def build(:quick_start), do: build_getting_started()
  def build(:authentication), do: build_authentication_tutorial()
  def build(:crud_operations), do: build_crud_tutorial()
  def build(:search_and_filter), do: build_search_tutorial()
  def build(:pagination), do: build_pagination_tutorial()
  def build(:error_handling), do: build_error_handling_tutorial()
  def build(:best_practices), do: build_best_practices_tutorial()

  @doc """
  Builds all available tutorials.
  """
  @spec build_all() :: [tutorial()]
  def build_all do
    [
      :quick_start,
      :authentication,
      :crud_operations,
      :search_and_filter,
      :pagination,
      :error_handling,
      :best_practices
    ]
    |> Enum.map(&build/1)
  end

  @doc """
  Exports a tutorial to the specified format.
  """
  @spec export(tutorial(), :markdown | :html | :json) :: String.t()
  def export(tutorial, format \\ :markdown)

  def export(tutorial, :markdown) do
    """
    # #{tutorial.title}

    #{tutorial.description}

    **Estimated Time**: #{tutorial.estimated_time}

    ## Prerequisites

    #{Enum.map_join(tutorial.prerequisites, "\n", &"- #{&1}")}

    ---

    #{Enum.map_join(tutorial.sections, "\n\n---\n\n", &section_to_markdown/1)}

    ---

    ## What's Next?

    #{Enum.map_join(tutorial.next_steps, "\n", &"- #{&1}")}
    """
  end

  def export(tutorial, :json) do
    Jason.encode!(tutorial, pretty: true)
  end

  def export(tutorial, :html) do
    markdown = export(tutorial, :markdown)
    wrap_html(tutorial.title, markdown)
  end

  @doc """
  Generates a tutorial index page.
  """
  @spec build_index() :: String.t()
  def build_index do
    tutorials = build_all()

    """
    # Prismatic API Tutorials

    Welcome to the Prismatic API tutorial library. Choose a tutorial below to get started.

    ## Available Tutorials

    #{Enum.map_join(tutorials, "\n\n", &tutorial_card/1)}

    ## Learning Path

    For the best learning experience, we recommend following this order:

    1. **Getting Started** - Make your first API call
    2. **Authentication** - Understand authentication options
    3. **CRUD Operations** - Learn basic data operations
    4. **Search and Filter** - Master querying data
    5. **Pagination** - Handle large datasets efficiently
    6. **Error Handling** - Build robust integrations
    7. **Best Practices** - Optimize your implementation

    ## Need Help?

    - Check the [API Reference](/api/swaggerui) for detailed endpoint documentation
    - Browse the [Changelog](/api/changelog) for recent updates
    - Contact support for personalized assistance
    """
  end

  # Private Functions - Tutorial Builders

  defp build_intro_section do
    endpoint_count = Registry.count()
    modules = Registry.all_endpoints() |> Enum.map(& &1.module) |> Enum.uniq() |> length()

    %{
      title: "Introduction",
      content: """
      The Prismatic API provides programmatic access to the entire platform.
      With #{endpoint_count} endpoints across #{modules} modules, you can:

      - Manage resources and configurations
      - Execute operations and workflows
      - Monitor system status and metrics
      - Integrate with external systems

      The API follows REST conventions and returns JSON responses.
      All endpoints are documented using OpenAPI 3.0.
      """,
      code_examples: [],
      tips: [
        "Use the interactive Swagger UI at /api/swaggerui to explore endpoints",
        "All API responses follow a consistent envelope format"
      ]
    }
  end

  defp build_auth_section do
    %{
      title: "Authentication",
      content: """
      All API requests (except health checks) require authentication.
      Include your API key in the `Authorization` header:
      """,
      code_examples: [
        %{
          language: "bash",
          code: """
          curl -H "Authorization: Bearer prism_your_api_key_here" \\
               https://api.prismatic-prod.fly.dev/api/v1/health
          """,
          description: "cURL example with Bearer token"
        },
        %{
          language: "javascript",
          code: """
          const response = await fetch('https://api.prismatic-prod.fly.dev/api/v1/health', {
            headers: {
              'Authorization': 'Bearer prism_your_api_key_here'
            }
          });
          """,
          description: "JavaScript fetch example"
        },
        %{
          language: "python",
          code: """
          import requests

          response = requests.get(
              'https://api.prismatic-prod.fly.dev/api/v1/health',
              headers={'Authorization': 'Bearer prism_your_api_key_here'}
          )
          """,
          description: "Python requests example"
        }
      ],
      tips: [
        "Never expose your API key in client-side code",
        "Use environment variables to store API keys",
        "Rotate keys regularly for security"
      ]
    }
  end

  defp build_first_call_section do
    sample_endpoint = find_simple_get_endpoint()

    code_examples =
      if sample_endpoint do
        [
          %{
            language: "bash",
            code: ExampleGenerator.generate_curl(sample_endpoint),
            description: "cURL request"
          },
          %{
            language: "javascript",
            code: ExampleGenerator.generate_javascript(sample_endpoint),
            description: "JavaScript implementation"
          },
          %{
            language: "python",
            code: ExampleGenerator.generate_python(sample_endpoint),
            description: "Python implementation"
          }
        ]
      else
        []
      end

    %{
      title: "Making Your First API Call",
      content: """
      Let's make your first API call! We'll start with a simple read operation.

      Choose your preferred language:
      """,
      code_examples: code_examples,
      tips: [
        "Start with GET requests to read data before making changes",
        "Use the health endpoint to verify your authentication works"
      ]
    }
  end

  defp build_response_section do
    %{
      title: "Understanding Responses",
      content: """
      All API responses follow a consistent format:

      **Success Response**:
      ```json
      {
        "ok": true,
        "data": { ... }
      }
      ```

      **Error Response**:
      ```json
      {
        "ok": false,
        "error": "Error message",
        "code": "ERROR_CODE",
        "details": { ... }
      }
      ```

      Always check the `ok` field first to determine if the request succeeded.
      """,
      code_examples: [
        %{
          language: "javascript",
          code: """
          const response = await fetch(url, options);
          const json = await response.json();

          if (json.ok) {
            // Handle success
            console.log('Data:', json.data);
          } else {
            // Handle error
            console.error('Error:', json.error, json.code);
          }
          """,
          description: "Handling API responses in JavaScript"
        }
      ],
      tips: [
        "The `code` field provides machine-readable error types",
        "The `details` field may contain field-level validation errors"
      ]
    }
  end

  defp build_next_steps_section do
    %{
      title: "Congratulations!",
      content: """
      You've made your first API call! Here's what to explore next:

      1. **API Reference**: Browse all #{Registry.count()} endpoints at `/api/swaggerui`
      2. **Authentication Deep Dive**: Learn about OAuth and API key management
      3. **Error Handling**: Build robust error handling into your integration
      4. **Rate Limits**: Understand and work within rate limits
      5. **Webhooks**: Set up real-time notifications for events
      """,
      code_examples: [],
      tips: []
    }
  end

  defp build_authentication_tutorial do
    %{
      type: :authentication,
      title: "Authentication Guide",
      description: "Complete guide to API authentication methods",
      estimated_time: "10 minutes",
      prerequisites: ["Basic understanding of HTTP headers", "API key from the dashboard"],
      sections: [
        %{
          title: "Authentication Methods",
          content: """
          The Prismatic API supports multiple authentication methods:

          1. **Bearer Token** (Recommended): API key in Authorization header
          2. **Session Cookie**: For browser-based access
          3. **OAuth 2.0**: For third-party integrations (coming soon)

          For most integrations, Bearer token authentication is recommended.
          """,
          code_examples: [],
          tips: []
        },
        %{
          title: "Using Bearer Tokens",
          content: """
          Include your API key in the Authorization header:

          ```
          Authorization: Bearer prism_xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx
          ```

          API keys start with `prism_` followed by 32 random characters.
          """,
          code_examples: [
            %{
              language: "bash",
              code: """
              # Set your API key as an environment variable
              export PRISMATIC_API_KEY="prism_your_key_here"

              # Use it in requests
              curl -H "Authorization: Bearer $PRISMATIC_API_KEY" \\
                   https://api.prismatic-prod.fly.dev/api/v1/health
              """,
              description: "Using environment variables for API keys"
            }
          ],
          tips: [
            "Store API keys in environment variables, not in code",
            "Use different keys for development and production"
          ]
        },
        %{
          title: "Token Scopes and Permissions",
          content: """
          API keys can be created with specific scopes to limit access:

          | Scope | Permissions |
          |-------|-------------|
          | `read` | Read-only access to all resources |
          | `write` | Create and update resources |
          | `admin` | Full administrative access |
          | `*` | All permissions (use with caution) |

          Request only the scopes your application needs.
          """,
          code_examples: [],
          tips: ["Follow the principle of least privilege"]
        },
        %{
          title: "Handling Authentication Errors",
          content: """
          Common authentication errors:

          - **401 Unauthorized**: Missing or invalid API key
          - **403 Forbidden**: Valid key but insufficient permissions
          - **429 Too Many Requests**: Rate limit exceeded
          """,
          code_examples: [
            %{
              language: "javascript",
              code: """
              async function apiCall(url) {
                const response = await fetch(url, {
                  headers: { 'Authorization': `Bearer ${API_KEY}` }
                });

                if (response.status === 401) {
                  throw new Error('Invalid or expired API key');
                }
                if (response.status === 403) {
                  throw new Error('Insufficient permissions');
                }
                if (response.status === 429) {
                  const retryAfter = response.headers.get('Retry-After');
                  throw new Error(`Rate limited. Retry after ${retryAfter}s`);
                }

                return response.json();
              }
              """,
              description: "Handling authentication errors"
            }
          ],
          tips: []
        }
      ],
      next_steps: [
        "Set up API key rotation",
        "Learn about OAuth 2.0 integration",
        "Implement proper error handling"
      ]
    }
  end

  defp build_crud_tutorial do
    %{
      type: :crud_operations,
      title: "CRUD Operations Tutorial",
      description: "Learn to Create, Read, Update, and Delete resources",
      estimated_time: "15 minutes",
      prerequisites: ["Completed Getting Started tutorial", "Understanding of REST APIs"],
      sections: [
        %{
          title: "Understanding CRUD",
          content: """
          CRUD operations map to HTTP methods:

          | Operation | HTTP Method | Example Path |
          |-----------|-------------|--------------|
          | Create | POST | `/api/v1/resource/create_item` |
          | Read | GET | `/api/v1/resource/get_item` |
          | Update | PUT/PATCH | `/api/v1/resource/update_item` |
          | Delete | DELETE | `/api/v1/resource/delete_item` |
          """,
          code_examples: [],
          tips: ["Use GET for reading, POST for creating, PUT/PATCH for updating"]
        },
        build_create_section(),
        build_read_section(),
        build_update_section(),
        build_delete_section()
      ],
      next_steps: [
        "Learn about batch operations",
        "Implement optimistic locking",
        "Explore search and filtering"
      ]
    }
  end

  defp build_create_section do
    create_endpoint = find_endpoint_by_prefix("create_")

    code =
      if create_endpoint do
        ExampleGenerator.generate_javascript(create_endpoint)
      else
        """
        const response = await fetch('/api/v1/resource/create_item', {
          method: 'POST',
          headers: {
            'Authorization': 'Bearer prism_xxx',
            'Content-Type': 'application/json'
          },
          body: JSON.stringify({
            name: 'New Item',
            description: 'Item description'
          })
        });
        """
      end

    %{
      title: "Create (POST)",
      content: """
      Creating resources uses the POST method with a JSON body.
      The response includes the created resource with its new ID.
      """,
      code_examples: [
        %{
          language: "javascript",
          code: code,
          description: "Creating a new resource"
        }
      ],
      tips: [
        "Check the response for the generated ID",
        "Validate required fields before sending"
      ]
    }
  end

  defp build_read_section do
    get_endpoint = find_endpoint_by_prefix("get_") || find_endpoint_by_prefix("list_")

    code =
      if get_endpoint do
        ExampleGenerator.generate_javascript(get_endpoint)
      else
        """
        const response = await fetch('/api/v1/resource/get_item?id=item_123', {
          headers: { 'Authorization': 'Bearer prism_xxx' }
        });
        """
      end

    %{
      title: "Read (GET)",
      content: """
      Reading resources uses the GET method. Parameters are typically
      passed as query strings for individual items or list filters.
      """,
      code_examples: [
        %{
          language: "javascript",
          code: code,
          description: "Reading a resource"
        }
      ],
      tips: [
        "Use list endpoints for collections, get endpoints for single items",
        "Include pagination parameters for large collections"
      ]
    }
  end

  defp build_update_section do
    update_endpoint = find_endpoint_by_prefix("update_")

    code =
      if update_endpoint do
        ExampleGenerator.generate_javascript(update_endpoint)
      else
        """
        const response = await fetch('/api/v1/resource/update_item', {
          method: 'PUT',
          headers: {
            'Authorization': 'Bearer prism_xxx',
            'Content-Type': 'application/json'
          },
          body: JSON.stringify({
            id: 'item_123',
            name: 'Updated Name'
          })
        });
        """
      end

    %{
      title: "Update (PUT/PATCH)",
      content: """
      Updating resources uses PUT (full update) or PATCH (partial update).
      Always include the resource ID in your request.
      """,
      code_examples: [
        %{
          language: "javascript",
          code: code,
          description: "Updating a resource"
        }
      ],
      tips: [
        "Use PATCH for partial updates to avoid overwriting fields",
        "Consider implementing optimistic locking with version fields"
      ]
    }
  end

  defp build_delete_section do
    delete_endpoint = find_endpoint_by_prefix("delete_") || find_endpoint_by_prefix("remove_")

    code =
      if delete_endpoint do
        ExampleGenerator.generate_javascript(delete_endpoint)
      else
        """
        const response = await fetch('/api/v1/resource/delete_item', {
          method: 'DELETE',
          headers: {
            'Authorization': 'Bearer prism_xxx',
            'Content-Type': 'application/json'
          },
          body: JSON.stringify({ id: 'item_123' })
        });
        """
      end

    %{
      title: "Delete (DELETE)",
      content: """
      Deleting resources uses the DELETE method.
      Deleted items may be soft-deleted and recoverable, depending on the resource type.
      """,
      code_examples: [
        %{
          language: "javascript",
          code: code,
          description: "Deleting a resource"
        }
      ],
      tips: [
        "Confirm before deleting - some deletions are permanent",
        "Check if the API supports soft-delete for recovery"
      ]
    }
  end

  defp build_search_tutorial do
    %{
      type: :search_and_filter,
      title: "Search and Filtering Tutorial",
      description: "Master advanced querying capabilities",
      estimated_time: "10 minutes",
      prerequisites: ["Completed CRUD tutorial"],
      sections: [
        %{
          title: "Basic Filtering",
          content: """
          Most list endpoints support filtering via query parameters:

          ```
          GET /api/v1/resource/list_items?status=active&type=premium
          ```
          """,
          code_examples: [],
          tips: ["Check endpoint documentation for available filters"]
        },
        %{
          title: "Search Queries",
          content: """
          Text search is supported on searchable fields:

          ```
          GET /api/v1/resource/search_items?query=search%20term
          ```
          """,
          code_examples: [],
          tips: ["URL-encode search terms", "Use quotes for exact matches"]
        }
      ],
      next_steps: ["Learn about pagination", "Explore sorting options"]
    }
  end

  defp build_pagination_tutorial do
    %{
      type: :pagination,
      title: "Pagination Tutorial",
      description: "Handle large datasets efficiently",
      estimated_time: "10 minutes",
      prerequisites: ["Completed CRUD tutorial"],
      sections: [
        %{
          title: "Pagination Parameters",
          content: """
          All list endpoints support pagination:

          | Parameter | Description | Default |
          |-----------|-------------|---------|
          | `page` | Page number (1-indexed) | 1 |
          | `per_page` | Items per page | 20 |
          | `limit` | Alias for per_page | 20 |
          | `offset` | Skip N items | 0 |
          """,
          code_examples: [
            %{
              language: "javascript",
              code: """
              async function fetchAllPages(endpoint) {
                let page = 1;
                let allItems = [];

                while (true) {
                  const response = await fetch(`${endpoint}?page=${page}&per_page=100`, {
                    headers: { 'Authorization': 'Bearer prism_xxx' }
                  });
                  const json = await response.json();

                  if (!json.ok || json.data.items.length === 0) break;

                  allItems = allItems.concat(json.data.items);
                  if (json.data.items.length < 100) break;

                  page++;
                }

                return allItems;
              }
              """,
              description: "Fetching all pages"
            }
          ],
          tips: [
            "Use reasonable page sizes (20-100 items)",
            "Check total_count to know when you've fetched everything"
          ]
        }
      ],
      next_steps: ["Implement cursor-based pagination", "Learn about streaming responses"]
    }
  end

  defp build_error_handling_tutorial do
    %{
      type: :error_handling,
      title: "Error Handling Tutorial",
      description: "Build robust API integrations",
      estimated_time: "15 minutes",
      prerequisites: ["Basic API understanding"],
      sections: [
        %{
          title: "Error Response Format",
          content: """
          All errors follow a consistent format:

          ```json
          {
            "ok": false,
            "error": "Human-readable message",
            "code": "MACHINE_READABLE_CODE",
            "details": { "field": ["error1", "error2"] }
          }
          ```
          """,
          code_examples: [],
          tips: []
        },
        %{
          title: "Common Error Codes",
          content: """
          | Code | HTTP Status | Description |
          |------|-------------|-------------|
          | `VALIDATION_ERROR` | 400 | Invalid request parameters |
          | `UNAUTHORIZED` | 401 | Authentication required |
          | `FORBIDDEN` | 403 | Insufficient permissions |
          | `NOT_FOUND` | 404 | Resource not found |
          | `RATE_LIMITED` | 429 | Too many requests |
          | `INTERNAL_ERROR` | 500 | Server error |
          """,
          code_examples: [
            %{
              language: "javascript",
              code: """
              class ApiError extends Error {
                constructor(response) {
                  super(response.error);
                  this.code = response.code;
                  this.details = response.details;
                }
              }

              async function apiRequest(url, options) {
                const response = await fetch(url, options);
                const json = await response.json();

                if (!json.ok) {
                  throw new ApiError(json);
                }

                return json.data;
              }
              """,
              description: "Custom error handling class"
            }
          ],
          tips: ["Always check the ok field", "Use error codes for programmatic handling"]
        },
        %{
          title: "Retry Strategies",
          content: """
          Implement retries for transient failures:

          - **429 Rate Limited**: Wait for Retry-After header
          - **500 Server Error**: Exponential backoff
          - **503 Unavailable**: Retry after brief delay
          """,
          code_examples: [
            %{
              language: "javascript",
              code: """
              async function fetchWithRetry(url, options, maxRetries = 3) {
                for (let attempt = 0; attempt < maxRetries; attempt++) {
                  try {
                    const response = await fetch(url, options);

                    if (response.status === 429) {
                      const retryAfter = response.headers.get('Retry-After') || 5;
                      await sleep(retryAfter * 1000);
                      continue;
                    }

                    if (response.status >= 500) {
                      await sleep(Math.pow(2, attempt) * 1000);
                      continue;
                    }

                    return response;
                  } catch (error) {
                    if (attempt === maxRetries - 1) throw error;
                    await sleep(Math.pow(2, attempt) * 1000);
                  }
                }
              }

              const sleep = (ms) => new Promise(resolve => setTimeout(resolve, ms));
              """,
              description: "Retry with exponential backoff"
            }
          ],
          tips: [
            "Don't retry 4xx errors (except 429)",
            "Set reasonable max retry limits"
          ]
        }
      ],
      next_steps: [
        "Implement circuit breakers",
        "Set up error monitoring",
        "Configure alerting for errors"
      ]
    }
  end

  defp build_best_practices_tutorial do
    %{
      type: :best_practices,
      title: "API Best Practices",
      description: "Optimize your API integration for production",
      estimated_time: "20 minutes",
      prerequisites: ["Completed all previous tutorials"],
      sections: [
        %{
          title: "Security Best Practices",
          content: """
          1. **Never expose API keys** in client-side code
          2. **Use HTTPS** for all API calls
          3. **Validate and sanitize** all input
          4. **Rotate keys** regularly
          5. **Use minimal scopes** for API keys
          """,
          code_examples: [],
          tips: []
        },
        %{
          title: "Performance Optimization",
          content: """
          1. **Use pagination** for large datasets
          2. **Cache responses** where appropriate
          3. **Batch requests** when possible
          4. **Use compression** (Accept-Encoding: gzip)
          5. **Monitor latency** and set timeouts
          """,
          code_examples: [],
          tips: ["Set reasonable timeouts to prevent hanging requests"]
        },
        %{
          title: "Reliability Patterns",
          content: """
          1. **Implement retries** with exponential backoff
          2. **Use circuit breakers** for failing endpoints
          3. **Handle rate limits** gracefully
          4. **Log all errors** for debugging
          5. **Monitor API health** proactively
          """,
          code_examples: [],
          tips: []
        }
      ],
      next_steps: [
        "Set up monitoring and alerting",
        "Implement comprehensive logging",
        "Create automated tests for your integration"
      ]
    }
  end

  # Private Functions - Utilities

  defp find_simple_get_endpoint do
    Registry.all_endpoints()
    |> Enum.find(fn e ->
      e.http_method == :get and e.arity <= 2
    end)
  end

  defp find_endpoint_by_prefix(prefix) do
    Registry.all_endpoints()
    |> Enum.find(&String.starts_with?(&1.action_name, prefix))
  end

  defp section_to_markdown(section) do
    code_blocks =
      section.code_examples
      |> Enum.map(fn ex ->
        """
        **#{ex.description}**:

        ```#{ex.language}
        #{String.trim(ex.code)}
        ```
        """
      end)
      |> Enum.join("\n\n")

    tips =
      if section.tips != [] do
        """

        **Tips**:
        #{Enum.map_join(section.tips, "\n", &"- #{&1}")}
        """
      else
        ""
      end

    """
    ## #{section.title}

    #{section.content}

    #{code_blocks}
    #{tips}
    """
  end

  defp tutorial_card(tutorial) do
    """
    ### #{tutorial.title}

    #{tutorial.description}

    - **Time**: #{tutorial.estimated_time}
    - **Type**: #{tutorial.type |> to_string() |> String.replace("_", " ") |> String.capitalize()}
    """
  end

  defp wrap_html(title, markdown) do
    """
    <!DOCTYPE html>
    <html lang="en">
    <head>
      <meta charset="UTF-8">
      <meta name="viewport" content="width=device-width, initial-scale=1.0">
      <title>#{title} - Prismatic API Tutorials</title>
      <style>
        body { font-family: system-ui, sans-serif; max-width: 800px; margin: 0 auto; padding: 20px; line-height: 1.6; }
        h1 { border-bottom: 2px solid #2563eb; padding-bottom: 10px; }
        h2 { color: #1e40af; margin-top: 40px; }
        h3 { color: #3730a3; }
        code { background: #f1f5f9; padding: 2px 6px; border-radius: 4px; font-size: 0.9em; }
        pre { background: #1e293b; color: #e2e8f0; padding: 16px; border-radius: 8px; overflow-x: auto; }
        pre code { background: none; color: inherit; }
        table { border-collapse: collapse; width: 100%; margin: 16px 0; }
        th, td { border: 1px solid #e2e8f0; padding: 8px 12px; text-align: left; }
        th { background: #f8fafc; }
        blockquote { border-left: 4px solid #3b82f6; padding-left: 16px; color: #475569; }
        ul, ol { padding-left: 24px; }
        li { margin: 8px 0; }
      </style>
    </head>
    <body>
    <pre>#{markdown}</pre>
    </body>
    </html>
    """
  end
end
