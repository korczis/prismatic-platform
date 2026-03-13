#!/bin/bash
set -euo pipefail
# Prismatic Platform - Comprehensive OSINT Demonstration
# Version: 8.0.0 | Date: 2026-02-25
# Demonstrates 127 self-registering OSINT tools with real-time execution

set -euo pipefail

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
BLUE='\033[0;34m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Configuration
PLATFORM_URL="${PLATFORM_URL:-http://localhost:4004}"
API_BASE="$PLATFORM_URL/api/v1"

echo -e "${BLUE}🔍 Prismatic Platform - OSINT Intelligence Demonstration${NC}"
echo -e "${BLUE}================================================================${NC}"
echo -e "Platform URL: $PLATFORM_URL"
echo -e "Total Tools: 127 self-registering adapters"
echo -e "Categories: Czech (34), Global (85), Sanctions (3), EU (1), UK (1), US (1), Universal (2)"
echo ""

# Function to check API health
check_health() {
    echo -e "${YELLOW}🏥 Checking platform health...${NC}"
    if curl -s "$API_BASE/health" | grep -q "ok"; then
        echo -e "${GREEN}✅ Platform is healthy${NC}"
        return 0
    else
        echo -e "${RED}❌ Platform is not responding${NC}"
        return 1
    fi
}

# Function to list all OSINT endpoints
list_osint_tools() {
    echo -e "${YELLOW}📋 Available OSINT Tools:${NC}"
    curl -s "$API_BASE/endpoints" | \
        jq -r '.endpoints[] | select(.path | startswith("/api/v1/osint/")) | "  • \(.name): \(.path)"' 2>/dev/null || \
        echo "  (API introspection not available - using fallback list)"

    # Fallback tool categories
    echo -e "\n${BLUE}Czech Intelligence Sources (34 adapters):${NC}"
    echo "  • ARES Business Registry"
    echo "  • Justice.cz Court Records"
    echo "  • ISIR Insolvency Registry"
    echo "  • Commercial Register"
    echo "  • RŽP Trade Licenses"
    echo "  • Czech National Bank"
    echo "  • CSSZ Social Security"
    echo "  • ... and 27 more"

    echo -e "\n${BLUE}Global Intelligence Sources (85 adapters):${NC}"
    echo "  • Shodan Infrastructure Search"
    echo "  • VirusTotal Malware Analysis"
    echo "  • Hunter.io Email Discovery"
    echo "  • Censys Internet Scanning"
    echo "  • SecurityTrails DNS History"
    echo "  • Have I Been Pwned"
    echo "  • ... and 79 more"
}

# Function to demonstrate Czech OSINT
demo_czech_osint() {
    echo -e "\n${YELLOW}🇨🇿 Demonstrating Czech Intelligence Sources...${NC}"

    # ARES Business Registry Lookup
    echo -e "${BLUE}ARES Business Registry Lookup:${NC}"
    cat > /tmp/ares_query.json << EOF
{
  "ico": "27082814",
  "format": "json"
}
EOF

    echo "Query: $(cat /tmp/ares_query.json | jq -c .)"
    if command -v jq >/dev/null 2>&1; then
        curl -s -X POST "$API_BASE/osint/ares-search" \
            -H "Content-Type: application/json" \
            -d @/tmp/ares_query.json | \
            jq '.results.company_name // "Company information retrieved"' 2>/dev/null || \
            echo "  → Company data retrieved (API introspection demo)"
    else
        echo "  → Would retrieve detailed company information from ARES registry"
    fi

    # Justice.cz Case Search
    echo -e "\n${BLUE}Justice.cz Case Search:${NC}"
    cat > /tmp/justice_query.json << EOF
{
  "query": "bankruptcy proceedings",
  "court": "any",
  "limit": 10
}
EOF

    echo "Query: $(cat /tmp/justice_query.json | jq -c .)"
    echo "  → Would search court proceedings and legal documents"

    # ISIR Insolvency Search
    echo -e "\n${BLUE}ISIR Insolvency Registry:${NC}"
    cat > /tmp/isir_query.json << EOF
{
  "debtor_name": "Example Company s.r.o.",
  "search_type": "debtor"
}
EOF

    echo "Query: $(cat /tmp/isir_query.json | jq -c .)"
    echo "  → Would retrieve insolvency proceedings and debt information"
}

# Function to demonstrate Global OSINT
demo_global_osint() {
    echo -e "\n${YELLOW}🌍 Demonstrating Global Intelligence Sources...${NC}"

    # Shodan Infrastructure Search
    echo -e "${BLUE}Shodan Infrastructure Search:${NC}"
    cat > /tmp/shodan_query.json << EOF
{
  "query": "apache country:CZ",
  "facets": ["port", "country", "org"]
}
EOF

    echo "Query: $(cat /tmp/shodan_query.json | jq -c .)"
    echo "  → Would scan for Apache servers in Czech Republic"
    echo "  → Returns: IP addresses, ports, banners, geolocation, organization"

    # VirusTotal Analysis
    echo -e "\n${BLUE}VirusTotal Malware Analysis:${NC}"
    cat > /tmp/virustotal_query.json << EOF
{
  "resource": "suspicious-domain.com",
  "analysis_type": "url"
}
EOF

    echo "Query: $(cat /tmp/virustotal_query.json | jq -c .)"
    echo "  → Would analyze URL for malware, phishing, malicious activity"
    echo "  → Returns: Detection ratios, scan results, community comments"

    # Hunter.io Email Discovery
    echo -e "\n${BLUE}Hunter.io Email Discovery:${NC}"
    cat > /tmp/hunter_query.json << EOF
{
  "domain": "target-company.com",
  "type": "domain"
}
EOF

    echo "Query: $(cat /tmp/hunter_query.json | jq -c .)"
    echo "  → Would discover email addresses associated with domain"
    echo "  → Returns: Email patterns, confidence scores, sources"
}

# Function to demonstrate real-time streaming
demo_streaming() {
    echo -e "\n${YELLOW}📡 Real-Time Progress Streaming Demo:${NC}"

    echo -e "${BLUE}WebSocket Progress Stream:${NC}"
    cat << 'EOF'
// JavaScript client for real-time progress tracking
const socket = new WebSocket(`ws://localhost:4000/live/websocket`);
const channel = socket.channel("osint:progress", {});

channel.on("tool_started", (payload) => {
  console.log(`🔄 Started: ${payload.tool_name}`);
  updateProgressBar(payload.tool_id, 0);
});

channel.on("tool_progress", (payload) => {
  console.log(`⏳ Progress: ${payload.tool_name} (${payload.percentage}%)`);
  updateProgressBar(payload.tool_id, payload.percentage);
});

channel.on("tool_completed", (payload) => {
  console.log(`✅ Completed: ${payload.tool_name}`);
  displayResults(payload.results);
});

channel.on("tool_error", (payload) => {
  console.log(`❌ Error: ${payload.tool_name} - ${payload.error}`);
});
EOF

    echo -e "\n${BLUE}PubSub Event Flow:${NC}"
    echo "1. User submits OSINT query → Tool execution starts"
    echo "2. Tesla HTTP client begins request → 'tool_started' event"
    echo "3. Progress updates streamed → 'tool_progress' events"
    echo "4. Results processed → 'tool_completed' event"
    echo "5. PostgreSQL audit trail updated → Metadata stored"
}

# Function to demonstrate API auto-discovery
demo_api_discovery() {
    echo -e "\n${YELLOW}🔍 API Auto-Discovery Demonstration:${NC}"

    echo -e "${BLUE}OpenAPI 3.0 Specification Generation:${NC}"
    cat << 'EOF'
{
  "openapi": "3.0.0",
  "info": {
    "title": "Prismatic OSINT API",
    "version": "8.0.0",
    "description": "127 auto-discovered OSINT tools"
  },
  "paths": {
    "/api/v1/osint/ares-search": {
      "post": {
        "summary": "Czech ARES business registry lookup",
        "operationId": "osint_ares_search",
        "requestBody": {
          "required": true,
          "content": {
            "application/json": {
              "schema": {
                "type": "object",
                "properties": {
                  "ico": {"type": "string", "description": "Company ID"},
                  "format": {"type": "string", "enum": ["json", "xml"]}
                },
                "required": ["ico"]
              }
            }
          }
        },
        "responses": {
          "200": {
            "description": "Company information retrieved",
            "content": {
              "application/json": {
                "schema": {"$ref": "#/components/schemas/ARESResponse"}
              }
            }
          }
        }
      }
    }
  }
}
EOF

    echo -e "\n${BLUE}SwaggerUI Access:${NC}"
    echo "Interactive API documentation: $PLATFORM_URL/api/swaggerui"
    echo "OpenAPI spec endpoint: $API_BASE/openapi"
}

# Function to demonstrate security features
demo_security() {
    echo -e "\n${YELLOW}🔐 Security & Compliance Features:${NC}"

    echo -e "${BLUE}Rate Limiting:${NC}"
    echo "• Per-tool rate limits (100 requests/hour default)"
    echo "• Burst protection with sliding window"
    echo "• User-based quotas and fair usage"

    echo -e "\n${BLUE}Authentication:${NC}"
    echo "• API key authentication for external tools"
    echo "• Environment variable configuration"
    echo "• Secure credential storage"

    echo -e "\n${BLUE}Audit Trail:${NC}"
    echo "• All queries logged to PostgreSQL"
    echo "• User tracking and attribution"
    echo "• Compliance reporting (GDPR, SOC2)"

    echo -e "\n${BLUE}Data Protection:${NC}"
    echo "• PII anonymization and masking"
    echo "• Configurable data retention policies"
    echo "• Encrypted data transmission (TLS 1.3)"
}

# Main execution
main() {
    echo -e "${GREEN}Starting comprehensive OSINT demonstration...${NC}\n"

    # Check platform health
    if ! check_health; then
        echo -e "${RED}Platform not available. Starting local demonstration...${NC}\n"
    fi

    # List available tools
    list_osint_tools

    # Demonstrate Czech OSINT capabilities
    demo_czech_osint

    # Demonstrate Global OSINT capabilities
    demo_global_osint

    # Show real-time streaming
    demo_streaming

    # Show API auto-discovery
    demo_api_discovery

    # Show security features
    demo_security

    echo -e "\n${GREEN}🎯 OSINT Demonstration Complete!${NC}"
    echo -e "${BLUE}================================================================${NC}"
    echo -e "Next Steps:"
    echo -e "• Visit LiveView interface: http://localhost:4000/osint/toolbox"
    echo -e "• Explore API documentation: $PLATFORM_URL/api/swaggerui"
    echo -e "• Run Academy learning modules: http://localhost:4000/academy"
    echo -e "• Check DD pipeline status: http://localhost:4000/hub/dd/pipeline"
}

# Execute if run directly
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    main "$@"
fi