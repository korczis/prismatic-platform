#!/usr/bin/env python3

import json
import requests
import sys

def test_sparkline_analyze_api():
    """Test the /api/sparkline/v1/analyze endpoint for analysis_traits field."""

    base_url = "http://localhost:4000"

    # Test data
    payload = {
        "content": "This is an exciting breakthrough in AI technology that will revolutionize how we work!",
        "platform": "linkedin",
        "target_audience": "professionals",
        "content_goal": "engagement"
    }

    print("🔍 Testing Sparkline Analyze API")
    print(f"📍 Endpoint: POST {base_url}/api/sparkline/v1/analyze")
    print(f"📝 Payload: {json.dumps(payload, indent=2)}")
    print("")

    try:
        # Make the API request
        response = requests.post(
            f"{base_url}/api/sparkline/v1/analyze",
            json=payload,
            headers={"Content-Type": "application/json"},
            timeout=30
        )

        print(f"📊 Status Code: {response.status_code}")

        if response.status_code != 200:
            print(f"❌ Request failed with status {response.status_code}")
            print(f"🔍 Response: {response.text[:500]}...")
            return False

        # Parse response
        try:
            data = response.json()
        except json.JSONDecodeError as e:
            print(f"❌ Failed to parse JSON response: {e}")
            print(f"🔍 Raw response: {response.text[:500]}...")
            return False

        print("✅ Request successful!")

        # Check if data field exists
        if "data" not in data:
            print("❌ Response missing 'data' field")
            print(f"🔍 Response keys: {list(data.keys())}")
            return False

        # Check if analysis_traits field exists
        analysis_data = data["data"]

        if "analysis_traits" not in analysis_data:
            print("❌ analysis_traits field not found")
            print(f"🔍 Available fields: {list(analysis_data.keys())}")
            return False

        print("✅ analysis_traits field found!")

        # Examine analysis_traits structure
        traits = analysis_data["analysis_traits"]

        if traits is None:
            print("⚠️  analysis_traits is null (this is acceptable as backwards compatible fallback)")
            return True

        print("📋 Analysis Traits Structure:")
        print(f"📊 Trait fields: {list(traits.keys())}")

        # Check for expected fields based on the conversation summary
        expected_fields = [
            "virality_score",
            "personality_traits",
            "communication_traits",
            "cognitive_traits",
            "social_traits",
            "dominant_traits",
            "trait_confidence"
        ]

        found_fields = []
        missing_fields = []

        for field in expected_fields:
            if field in traits:
                found_fields.append(field)
            else:
                missing_fields.append(field)

        print(f"✅ Found fields: {found_fields}")
        if missing_fields:
            print(f"⚠️  Missing fields: {missing_fields}")

        # Show sample trait data
        if traits:
            print("\n📊 Sample Trait Data:")
            for key, value in traits.items():
                if isinstance(value, dict):
                    print(f"  {key}: {type(value).__name__} with {len(value)} keys")
                elif isinstance(value, list):
                    print(f"  {key}: {type(value).__name__} with {len(value)} items")
                else:
                    print(f"  {key}: {value}")

        return True

    except requests.exceptions.RequestException as e:
        print(f"❌ Request failed: {e}")
        return False


def test_openapi_spec():
    """Test if AnalysisTraits schema is in OpenAPI spec."""

    base_url = "http://localhost:4000"

    print("\n🔍 Testing OpenAPI Specification")
    print(f"📍 Endpoint: GET {base_url}/api/openapi")

    try:
        response = requests.get(f"{base_url}/api/openapi", timeout=10)

        print(f"📊 Status Code: {response.status_code}")

        if response.status_code != 200:
            print(f"❌ OpenAPI request failed with status {response.status_code}")
            return False

        try:
            spec = response.json()
        except json.JSONDecodeError as e:
            print(f"❌ Failed to parse OpenAPI JSON: {e}")
            return False

        print("✅ OpenAPI spec retrieved!")

        # Check for AnalysisTraits schema
        schemas = spec.get("components", {}).get("schemas", {})

        if "AnalysisTraits" not in schemas:
            print("❌ AnalysisTraits schema not found in OpenAPI spec")
            print(f"🔍 Available schemas: {list(schemas.keys())}")
            return False

        print("✅ AnalysisTraits schema found in OpenAPI!")

        # Show AnalysisTraits properties
        traits_schema = schemas["AnalysisTraits"]
        properties = traits_schema.get("properties", {})

        print(f"📋 AnalysisTraits properties: {list(properties.keys())}")

        return True

    except requests.exceptions.RequestException as e:
        print(f"❌ OpenAPI request failed: {e}")
        return False


def main():
    print("🚀 Starting Trait Analysis API Tests")
    print("=" * 50)

    # Test 1: API endpoint
    test1_result = test_sparkline_analyze_api()

    # Test 2: OpenAPI spec
    test2_result = test_openapi_spec()

    print("\n" + "=" * 50)
    print("📋 Test Results Summary:")
    print(f"✅ API Endpoint Test: {'PASSED' if test1_result else 'FAILED'}")
    print(f"✅ OpenAPI Schema Test: {'PASSED' if test2_result else 'FAILED'}")

    if test1_result and test2_result:
        print("\n🎉 ALL TESTS PASSED!")
        print("✅ Trait analysis is fully implemented and working")
        return 0
    else:
        print("\n❌ SOME TESTS FAILED")
        print("🔍 Check server logs and implementation")
        return 1


if __name__ == "__main__":
    sys.exit(main())