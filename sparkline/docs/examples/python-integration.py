"""
Sparkline Image Analysis Integration - Python Example

This example demonstrates how to integrate the Sparkline API with image analysis
support in Python applications.

Requirements:
- Python 3.7+
- pip install requests pillow

Author: Sparkline Team
License: MIT
"""

import os
import base64
import json
import mimetypes
from dataclasses import dataclass
from enum import Enum
from pathlib import Path
from typing import Optional, Dict, Any, List, Union
from urllib.parse import urlparse

import requests
from PIL import Image
from io import BytesIO


class Platform(Enum):
    """Supported social media platforms"""
    X = "x"
    LINKEDIN = "linkedin"
    INSTAGRAM = "instagram"
    TIKTOK = "tiktok"
    THREADS = "threads"


class Decision(Enum):
    """Analysis decision types"""
    POST = "post"
    REVISE_CONTENT = "revise_content"
    DO_NOT_POST = "do_not_post"


class VisionStatus(Enum):
    """Vision analysis status"""
    SUCCESS = "success"
    FAILED = "failed"
    NOT_REQUESTED = "not_requested"


@dataclass
class AnalysisResult:
    """Structured analysis result"""
    score: float
    confidence: float
    uncertainty: float
    decision: Decision
    decision_label: str
    epistemic_status: str
    input_type: str
    vision_analyzed: bool
    vision_status: Optional[VisionStatus] = None
    vision_confidence: Optional[float] = None
    dominant_traits: List[Dict[str, Any]] = None
    raw_response: Dict[str, Any] = None

    @classmethod
    def from_response(cls, response: Dict[str, Any]) -> 'AnalysisResult':
        """Create AnalysisResult from API response"""
        analysis = response['analysis']
        meta = response['meta']
        vision = meta.get('vision', {})

        return cls(
            score=analysis['score'],
            confidence=analysis['confidence'],
            uncertainty=analysis['uncertainty'],
            decision=Decision(analysis['decision']),
            decision_label=analysis['decision_label'],
            epistemic_status=analysis['epistemic_status'],
            input_type=meta['input_type'],
            vision_analyzed=meta.get('vision_analyzed', False),
            vision_status=VisionStatus(vision.get('status', 'not_requested')) if vision else None,
            vision_confidence=vision.get('confidence') if vision else None,
            dominant_traits=response.get('analysis_traits', {}).get('dominant_traits', []),
            raw_response=response
        )

    def should_post(self) -> bool:
        """Check if content should be posted"""
        return self.decision == Decision.POST

    def get_improvement_suggestions(self) -> List[str]:
        """Get counterfactual improvement suggestions"""
        suggestions = []
        for cf in self.raw_response.get('counterfactuals', []):
            suggestions.append(f"{cf['change']}: +{cf['delta']:.1f}% improvement")
        return suggestions


class SparklineError(Exception):
    """Custom exception for Sparkline API errors"""
    def __init__(self, message: str, code: str = None, details: str = None):
        super().__init__(message)
        self.code = code
        self.details = details


class SparklineClient:
    """
    Sparkline API Client for image and text analysis

    Example:
        client = SparklineClient(api_key="***REMOVED***")
        result = client.analyze(content="Hello world!", platform=Platform.X)
        print(f"Score: {result.score}")
    """

    def __init__(
        self,
        api_key: str,
        base_url: str = "https://api.sparkline.com",
        timeout: int = 30,
        verify_ssl: bool = True
    ):
        """
        Initialize Sparkline client

        Args:
            api_key: Your Sparkline API key
            base_url: API base URL
            timeout: Request timeout in seconds
            verify_ssl: Whether to verify SSL certificates
        """
        self.api_key = api_key
        self.base_url = base_url.rstrip('/')
        self.timeout = timeout
        self.verify_ssl = verify_ssl

        # Setup session with default headers
        self.session = requests.Session()
        self.session.headers.update({
            'Authorization': f'Bearer {api_key}',
            'Content-Type': 'application/json'
        })

    def analyze(
        self,
        content: Optional[str] = None,
        image_url: Optional[str] = None,
        image_path: Optional[Union[str, Path]] = None,
        image_data: Optional[bytes] = None,
        platform: Union[Platform, str] = Platform.X,
        timing: str = "now",
        raw_response: bool = False
    ) -> Union[AnalysisResult, Dict[str, Any]]:
        """
        Analyze content with optional image

        Args:
            content: Text content to analyze
            image_url: URL to image (HTTPS required)
            image_path: Local path to image file
            image_data: Raw image bytes
            platform: Target social media platform
            timing: Posting time preference ('now', 'morning', 'evening')
            raw_response: Return raw API response instead of AnalysisResult

        Returns:
            AnalysisResult object or raw response dict

        Raises:
            SparklineError: If API returns an error
            ValueError: If no input provided
        """
        # Build payload
        payload = self._build_payload(
            content, image_url, image_path, image_data, platform, timing
        )

        # Make API request
        try:
            response = self.session.post(
                f"{self.base_url}/api/sparkline/v1/analyze",
                json=payload,
                timeout=self.timeout,
                verify=self.verify_ssl
            )
            response.raise_for_status()

        except requests.exceptions.HTTPError as e:
            self._handle_error(e.response)
        except requests.exceptions.RequestException as e:
            raise SparklineError(f"Network error: {str(e)}")

        # Parse response
        data = response.json()

        if raw_response:
            return data
        return AnalysisResult.from_response(data)

    def analyze_text(
        self,
        content: str,
        platform: Union[Platform, str] = Platform.X
    ) -> AnalysisResult:
        """Convenience method for text-only analysis"""
        return self.analyze(content=content, platform=platform)

    def analyze_image(
        self,
        image_url: str,
        platform: Union[Platform, str] = Platform.INSTAGRAM
    ) -> AnalysisResult:
        """Convenience method for image-only analysis"""
        return self.analyze(image_url=image_url, platform=platform)

    def analyze_with_image(
        self,
        content: str,
        image_url: str,
        platform: Union[Platform, str] = Platform.INSTAGRAM
    ) -> AnalysisResult:
        """Convenience method for combined text+image analysis"""
        return self.analyze(content=content, image_url=image_url, platform=platform)

    def analyze_batch(
        self,
        items: List[Dict[str, Any]],
        max_workers: int = 5
    ) -> List[Dict[str, Any]]:
        """
        Analyze multiple items in batch

        Args:
            items: List of analysis parameters
            max_workers: Maximum concurrent requests

        Returns:
            List of results with status and errors
        """
        from concurrent.futures import ThreadPoolExecutor, as_completed

        results = []

        with ThreadPoolExecutor(max_workers=max_workers) as executor:
            # Submit all tasks
            future_to_item = {
                executor.submit(self.analyze, **item, raw_response=True): item
                for item in items
            }

            # Collect results
            for future in as_completed(future_to_item):
                item = future_to_item[future]
                try:
                    result = future.result()
                    results.append({
                        'item': item,
                        'status': 'success',
                        'result': result,
                        'error': None
                    })
                except Exception as e:
                    results.append({
                        'item': item,
                        'status': 'failed',
                        'result': None,
                        'error': str(e)
                    })

        return results

    def validate_image(self, image_path: Union[str, Path]) -> bool:
        """
        Validate image before sending to API

        Args:
            image_path: Path to image file

        Returns:
            True if image is valid

        Raises:
            ValueError: If image is invalid
        """
        path = Path(image_path)

        # Check file exists
        if not path.exists():
            raise ValueError(f"Image file not found: {image_path}")

        # Check file size (10MB limit)
        size_mb = path.stat().st_size / (1024 * 1024)
        if size_mb > 10:
            raise ValueError(f"Image too large: {size_mb:.1f}MB (max 10MB)")

        # Check format
        try:
            with Image.open(path) as img:
                if img.format not in ['PNG', 'JPEG', 'WEBP']:
                    raise ValueError(f"Unsupported format: {img.format}")

                # Check dimensions
                if img.width > 4096 or img.height > 4096:
                    raise ValueError(f"Image dimensions too large: {img.width}x{img.height}")

        except IOError:
            raise ValueError("Invalid image file")

        return True

    def _build_payload(
        self,
        content: Optional[str],
        image_url: Optional[str],
        image_path: Optional[Union[str, Path]],
        image_data: Optional[bytes],
        platform: Union[Platform, str],
        timing: str
    ) -> Dict[str, Any]:
        """Build API request payload"""
        payload = {}

        # Add platform
        if isinstance(platform, Platform):
            payload['platform'] = platform.value
        else:
            payload['platform'] = platform

        # Add timing
        payload['timing'] = timing

        # Add content
        if content:
            payload['content'] = content

        # Add image (priority: URL > data > path)
        if image_url:
            payload['image_url'] = image_url
        elif image_data:
            # Convert bytes to base64 data URI
            mime_type = self._detect_mime_type(image_data)
            base64_data = base64.b64encode(image_data).decode('utf-8')
            payload['image_data'] = f"data:{mime_type};base64,{base64_data}"
        elif image_path:
            # Read file and convert to base64
            path = Path(image_path)
            self.validate_image(path)

            with open(path, 'rb') as f:
                file_data = f.read()

            mime_type = mimetypes.guess_type(str(path))[0] or 'image/jpeg'
            base64_data = base64.b64encode(file_data).decode('utf-8')
            payload['image_data'] = f"data:{mime_type};base64,{base64_data}"

        # Validate input
        if not any([content, image_url, image_data, image_path]):
            raise ValueError("Must provide content, image_url, image_path, or image_data")

        return payload

    def _detect_mime_type(self, data: bytes) -> str:
        """Detect MIME type from image bytes"""
        # Check magic bytes
        if data.startswith(b'\x89PNG'):
            return 'image/png'
        elif data.startswith(b'\xff\xd8\xff'):
            return 'image/jpeg'
        elif data.startswith(b'RIFF') and data[8:12] == b'WEBP':
            return 'image/webp'

        # Default to JPEG
        return 'image/jpeg'

    def _handle_error(self, response: requests.Response):
        """Handle API error response"""
        try:
            error_data = response.json()
            error = error_data.get('error', {})

            raise SparklineError(
                message=error.get('message', 'API error'),
                code=error.get('code'),
                details=error.get('details')
            )
        except json.JSONDecodeError:
            raise SparklineError(f"API error: {response.status_code}")


# ==============================================================================
# USAGE EXAMPLES
# ==============================================================================

def run_examples():
    """Run comprehensive examples of the Sparkline API"""

    # Initialize client
    api_key = os.environ.get('SPARKLINE_API_KEY')
    if not api_key:
        print("Please set SPARKLINE_API_KEY environment variable")
        return

    client = SparklineClient(api_key)

    try:
        # Example 1: Text-only analysis
        print("\n=== Example 1: Text-Only Analysis ===")
        result = client.analyze_text(
            "Just launched our new AI platform! 🚀 After months of development, "
            "we're ready to help businesses transform their data.",
            platform=Platform.LINKEDIN
        )
        print(f"Score: {result.score}")
        print(f"Decision: {result.decision_label}")
        print(f"Should post: {result.should_post()}")
        print(f"Input type: {result.input_type}")

        # Example 2: Image-only analysis
        print("\n=== Example 2: Image-Only Analysis ===")
        result = client.analyze_image(
            "https://example.com/product-screenshot.png",
            platform=Platform.X
        )
        print(f"Score: {result.score}")
        print(f"Vision status: {result.vision_status}")
        print(f"Vision confidence: {result.vision_confidence}")

        # Example 3: Combined text + image
        print("\n=== Example 3: Combined Analysis ===")
        result = client.analyze_with_image(
            "Check out this amazing sunset! 🌅 #nature #photography",
            "https://example.com/sunset.jpg",
            platform=Platform.INSTAGRAM
        )
        print(f"Score: {result.score}")
        print(f"Input type: {result.input_type}")
        print(f"Vision analyzed: {result.vision_analyzed}")

        # Show dominant traits
        print("\nDominant traits:")
        for trait in result.dominant_traits:
            print(f"  - {trait['trait']}: {trait['score']:.2f} ({trait['category']})")

        # Show improvement suggestions
        print("\nImprovement suggestions:")
        for suggestion in result.get_improvement_suggestions():
            print(f"  - {suggestion}")

        # Example 4: Local image file
        print("\n=== Example 4: Local Image File ===")
        # Create a sample image for testing
        sample_image_path = Path("sample_image.png")
        if sample_image_path.exists():
            result = client.analyze(
                content="Our new product design!",
                image_path=sample_image_path,
                platform=Platform.LINKEDIN
            )
            print(f"Analysis complete: {result.decision}")
        else:
            print("Skipping (sample_image.png not found)")

        # Example 5: Error handling
        print("\n=== Example 5: Error Handling ===")
        try:
            # Try to analyze a GIF (not supported)
            client.analyze(
                image_url="https://example.com/animated.gif",
                platform=Platform.X
            )
        except SparklineError as e:
            print(f"Error code: {e.code}")
            print(f"Error message: {e}")
            print(f"Error details: {e.details}")

        # Example 6: Batch processing
        print("\n=== Example 6: Batch Processing ===")
        batch_items = [
            {'content': 'First post about AI', 'platform': 'x'},
            {'content': 'Product launch!', 'image_url': 'https://example.com/product.png'},
            {'image_url': 'https://example.com/infographic.png', 'platform': 'linkedin'}
        ]

        batch_results = client.analyze_batch(batch_items)
        for i, result in enumerate(batch_results):
            print(f"Item {i+1}: {result['status']}")
            if result['status'] == 'success':
                analysis = result['result']['analysis']
                print(f"  Score: {analysis['score']}")
                print(f"  Decision: {analysis['decision']}")

        # Example 7: Image validation
        print("\n=== Example 7: Image Validation ===")
        test_image = Path("test_image.jpg")
        if test_image.exists():
            try:
                is_valid = client.validate_image(test_image)
                print(f"Image valid: {is_valid}")
            except ValueError as e:
                print(f"Image validation failed: {e}")
        else:
            print("Skipping (test_image.jpg not found)")

        # Example 8: Advanced configuration
        print("\n=== Example 8: Platform Comparison ===")
        content = "Excited to announce our breakthrough in quantum computing!"

        platforms_results = {}
        for platform in [Platform.X, Platform.LINKEDIN, Platform.INSTAGRAM]:
            result = client.analyze_text(content, platform)
            platforms_results[platform.value] = {
                'score': result.score,
                'decision': result.decision.value,
                'confidence': result.confidence
            }

        print("Platform comparison:")
        for platform, metrics in platforms_results.items():
            print(f"  {platform}: Score={metrics['score']:.1f}, "
                  f"Decision={metrics['decision']}, "
                  f"Confidence={metrics['confidence']:.2f}")

    except Exception as e:
        print(f"Example failed: {e}")


# ==============================================================================
# DJANGO INTEGRATION EXAMPLE
# ==============================================================================

class SparklineMiddleware:
    """
    Django middleware for content validation using Sparkline

    Add to settings.py:
    MIDDLEWARE = [
        ...
        'your_app.middleware.SparklineMiddleware',
    ]
    """

    def __init__(self, get_response):
        self.get_response = get_response
        self.client = SparklineClient(os.environ.get('SPARKLINE_API_KEY'))

    def __call__(self, request):
        # Process request
        if request.method == 'POST' and '/api/posts' in request.path:
            self.validate_content(request)

        response = self.get_response(request)
        return response

    def validate_content(self, request):
        """Validate content before posting"""
        import json

        try:
            data = json.loads(request.body)
            result = self.client.analyze(
                content=data.get('content'),
                image_url=data.get('image_url'),
                platform=data.get('platform', 'x')
            )

            # Attach analysis to request
            request.sparkline_analysis = result

            # Block low-quality content
            if not result.should_post():
                from django.http import JsonResponse
                return JsonResponse({
                    'error': 'Content does not meet quality standards',
                    'recommendation': result.decision_label,
                    'score': result.score
                }, status=400)

        except Exception as e:
            # Log error but don't block request
            import logging
            logging.error(f"Sparkline validation failed: {e}")


# ==============================================================================
# FLASK INTEGRATION EXAMPLE
# ==============================================================================

def create_sparkline_blueprint(api_key: str):
    """
    Create Flask blueprint for Sparkline integration

    Usage:
    app.register_blueprint(create_sparkline_blueprint(api_key))
    """
    from flask import Blueprint, request, jsonify

    bp = Blueprint('sparkline', __name__, url_prefix='/api/sparkline')
    client = SparklineClient(api_key)

    @bp.route('/analyze', methods=['POST'])
    def analyze_content():
        """Analyze content endpoint"""
        data = request.json

        try:
            result = client.analyze(
                content=data.get('content'),
                image_url=data.get('image_url'),
                platform=data.get('platform', 'x'),
                raw_response=True
            )
            return jsonify(result)

        except SparklineError as e:
            return jsonify({
                'error': {
                    'code': e.code,
                    'message': str(e),
                    'details': e.details
                }
            }), 400
        except Exception as e:
            return jsonify({
                'error': {
                    'message': str(e)
                }
            }), 500

    @bp.route('/validate', methods=['POST'])
    def validate_before_post():
        """Validate content before posting"""
        data = request.json

        try:
            result = client.analyze(
                content=data.get('content'),
                image_url=data.get('image_url'),
                platform=data.get('platform', 'x')
            )

            return jsonify({
                'should_post': result.should_post(),
                'score': result.score,
                'confidence': result.confidence,
                'decision': result.decision.value,
                'suggestions': result.get_improvement_suggestions()
            })

        except Exception as e:
            return jsonify({'error': str(e)}), 500

    return bp


# ==============================================================================
# ASYNC SUPPORT (Python 3.7+)
# ==============================================================================

try:
    import asyncio
    import aiohttp

    class AsyncSparklineClient:
        """Async version of SparklineClient using aiohttp"""

        def __init__(self, api_key: str, base_url: str = "https://api.sparkline.com"):
            self.api_key = api_key
            self.base_url = base_url.rstrip('/')
            self.headers = {
                'Authorization': f'Bearer {api_key}',
                'Content-Type': 'application/json'
            }

        async def analyze(self, **kwargs) -> AnalysisResult:
            """Async analyze method"""
            # Build payload (reuse sync method logic)
            sync_client = SparklineClient(self.api_key)
            payload = sync_client._build_payload(
                kwargs.get('content'),
                kwargs.get('image_url'),
                kwargs.get('image_path'),
                kwargs.get('image_data'),
                kwargs.get('platform', Platform.X),
                kwargs.get('timing', 'now')
            )

            async with aiohttp.ClientSession() as session:
                async with session.post(
                    f"{self.base_url}/api/sparkline/v1/analyze",
                    json=payload,
                    headers=self.headers
                ) as response:
                    if response.status != 200:
                        error_data = await response.json()
                        error = error_data.get('error', {})
                        raise SparklineError(
                            error.get('message', 'API error'),
                            error.get('code')
                        )

                    data = await response.json()
                    return AnalysisResult.from_response(data)

        async def analyze_batch(self, items: List[Dict]) -> List[AnalysisResult]:
            """Analyze multiple items concurrently"""
            tasks = [self.analyze(**item) for item in items]
            return await asyncio.gather(*tasks, return_exceptions=True)

except ImportError:
    # aiohttp not installed
    pass


# ==============================================================================
# MAIN
# ==============================================================================

if __name__ == "__main__":
    run_examples()