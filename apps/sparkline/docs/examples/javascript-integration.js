/**
 * Sparkline Image Analysis Integration - JavaScript/Node.js Example
 *
 * This example demonstrates how to integrate the Sparkline API with image analysis
 * support in a Node.js application.
 *
 * Requirements:
 * - Node.js 14+
 * - npm install axios form-data
 */

const axios = require('axios');
const fs = require('fs');
const FormData = require('form-data');

/**
 * Sparkline API Client for image and text analysis
 */
class SparklineClient {
  constructor(apiKey, options = {}) {
    this.apiKey = apiKey;
    this.baseURL = options.baseURL || 'https://api.sparkline.com';
    this.timeout = options.timeout || 30000; // 30 seconds default

    // Create axios instance with defaults
    this.client = axios.create({
      baseURL: this.baseURL,
      timeout: this.timeout,
      headers: {
        'Authorization': `Bearer ${this.apiKey}`,
        'Content-Type': 'application/json'
      }
    });

    // Add response interceptor for error handling
    this.client.interceptors.response.use(
      response => response,
      error => this.handleError(error)
    );
  }

  /**
   * Analyze content with optional image
   *
   * @param {Object} params - Analysis parameters
   * @param {string} [params.content] - Text content to analyze
   * @param {string} [params.imageUrl] - URL to image
   * @param {string} [params.imagePath] - Local path to image file
   * @param {Buffer} [params.imageBuffer] - Image buffer for in-memory images
   * @param {string} [params.platform='x'] - Target platform
   * @param {string} [params.timing='now'] - Posting time preference
   * @returns {Promise<Object>} Analysis results
   */
  async analyze(params = {}) {
    const payload = {
      platform: params.platform || 'x',
      timing: params.timing || 'now'
    };

    // Add text content if provided
    if (params.content) {
      payload.content = params.content;
    }

    // Handle image input (priority: URL > Buffer > Path)
    if (params.imageUrl) {
      payload.image_url = params.imageUrl;
    } else if (params.imageBuffer) {
      // Convert buffer to base64 data URI
      const base64 = params.imageBuffer.toString('base64');
      const mimeType = this.detectMimeType(params.imageBuffer);
      payload.image_data = `data:${mimeType};base64,${base64}`;
    } else if (params.imagePath) {
      // Read file and convert to base64
      const imageBuffer = fs.readFileSync(params.imagePath);
      const base64 = imageBuffer.toString('base64');
      const mimeType = this.detectMimeTypeFromPath(params.imagePath);
      payload.image_data = `data:${mimeType};base64,${base64}`;
    }

    // Validate input
    if (!payload.content && !payload.image_url && !payload.image_data) {
      throw new Error('Must provide content, imageUrl, imageBuffer, or imagePath');
    }

    // Make API request
    const response = await this.client.post('/api/sparkline/v1/analyze', payload);
    return response.data;
  }

  /**
   * Analyze text only (convenience method)
   */
  async analyzeText(content, platform = 'x') {
    return this.analyze({ content, platform });
  }

  /**
   * Analyze image only (convenience method)
   */
  async analyzeImage(imageUrl, platform = 'instagram') {
    return this.analyze({ imageUrl, platform });
  }

  /**
   * Analyze text with image (convenience method)
   */
  async analyzeWithImage(content, imageUrl, platform = 'instagram') {
    return this.analyze({ content, imageUrl, platform });
  }

  /**
   * Batch analyze multiple items
   */
  async analyzeBatch(items) {
    const results = await Promise.allSettled(
      items.map(item => this.analyze(item))
    );

    return results.map((result, index) => ({
      ...items[index],
      status: result.status,
      result: result.status === 'fulfilled' ? result.value : null,
      error: result.status === 'rejected' ? result.reason : null
    }));
  }

  /**
   * Detect MIME type from buffer (simple detection)
   */
  detectMimeType(buffer) {
    const signature = buffer.toString('hex', 0, 4);

    if (signature.startsWith('89504e47')) return 'image/png';
    if (signature.startsWith('ffd8ff')) return 'image/jpeg';
    if (signature.startsWith('52494646')) return 'image/webp';

    // Default to JPEG if unknown
    return 'image/jpeg';
  }

  /**
   * Detect MIME type from file path
   */
  detectMimeTypeFromPath(path) {
    const ext = path.split('.').pop().toLowerCase();
    const mimeTypes = {
      'png': 'image/png',
      'jpg': 'image/jpeg',
      'jpeg': 'image/jpeg',
      'webp': 'image/webp'
    };
    return mimeTypes[ext] || 'image/jpeg';
  }

  /**
   * Handle API errors
   */
  handleError(error) {
    if (error.response) {
      // API returned an error response
      const apiError = error.response.data.error || {};
      const errorMessage = `Sparkline API Error: ${apiError.message || 'Unknown error'}`;
      const enhancedError = new Error(errorMessage);
      enhancedError.code = apiError.code;
      enhancedError.details = apiError.details;
      enhancedError.status = error.response.status;
      throw enhancedError;
    } else if (error.request) {
      // Request was made but no response received
      throw new Error(`Network error: No response from Sparkline API`);
    } else {
      // Error in request configuration
      throw error;
    }
  }

  /**
   * Check if vision analysis was successful
   */
  static isVisionSuccessful(result) {
    return result?.meta?.vision?.status === 'success';
  }

  /**
   * Get vision confidence score
   */
  static getVisionConfidence(result) {
    return result?.meta?.vision?.confidence || null;
  }

  /**
   * Check if content should be posted
   */
  static shouldPost(result) {
    return result?.analysis?.decision === 'post';
  }

  /**
   * Get dominant traits from analysis
   */
  static getDominantTraits(result) {
    return result?.analysis_traits?.dominant_traits || [];
  }
}

// ============================================================================
// USAGE EXAMPLES
// ============================================================================

async function runExamples() {
  // Initialize client
  const client = new SparklineClient(process.env.SPARKLINE_API_KEY);

  try {
    // Example 1: Text-only analysis
    console.log('\n=== Example 1: Text-Only Analysis ===');
    const textResult = await client.analyzeText(
      'Just launched our new AI-powered analytics platform! 🚀 After months of development, we are ready to revolutionize how businesses understand their data.',
      'linkedin'
    );
    console.log('Score:', textResult.analysis.score);
    console.log('Decision:', textResult.analysis.decision_label);
    console.log('Input type:', textResult.meta.input_type);

    // Example 2: Image-only analysis
    console.log('\n=== Example 2: Image-Only Analysis ===');
    const imageResult = await client.analyzeImage(
      'https://example.com/product-screenshot.png',
      'x'
    );
    console.log('Score:', imageResult.analysis.score);
    console.log('Vision status:', imageResult.meta.vision.status);
    console.log('Vision confidence:', imageResult.meta.vision.confidence);

    // Example 3: Combined text + image
    console.log('\n=== Example 3: Combined Analysis ===');
    const combinedResult = await client.analyzeWithImage(
      'Check out this stunning sunset from my morning hike! 🌅 #nature #hiking',
      'https://example.com/sunset.jpg',
      'instagram'
    );
    console.log('Score:', combinedResult.analysis.score);
    console.log('Input type:', combinedResult.meta.input_type);
    console.log('Vision analyzed:', combinedResult.meta.vision_analyzed);

    // Example 4: Local image file
    console.log('\n=== Example 4: Local Image File ===');
    const localImageResult = await client.analyze({
      content: 'Our new product design is here!',
      imagePath: './product-mockup.png',
      platform: 'linkedin'
    });
    console.log('Analysis complete:', SparklineClient.shouldPost(localImageResult));

    // Example 5: Error handling
    console.log('\n=== Example 5: Error Handling ===');
    try {
      await client.analyze({
        imageUrl: 'https://example.com/animated.gif', // GIF not supported
        platform: 'x'
      });
    } catch (error) {
      console.log('Error code:', error.code);
      console.log('Error message:', error.message);
      console.log('Error details:', error.details);
    }

    // Example 6: Batch processing
    console.log('\n=== Example 6: Batch Processing ===');
    const batchItems = [
      { content: 'First post', platform: 'x' },
      { content: 'Second post', imageUrl: 'https://example.com/image.png', platform: 'instagram' },
      { imageUrl: 'https://example.com/infographic.png', platform: 'linkedin' }
    ];

    const batchResults = await client.analyzeBatch(batchItems);
    batchResults.forEach((item, index) => {
      console.log(`Item ${index + 1}:`, item.status);
      if (item.result) {
        console.log('  Score:', item.result.analysis.score);
        console.log('  Decision:', item.result.analysis.decision);
      }
    });

    // Example 7: Vision fallback handling
    console.log('\n=== Example 7: Vision Fallback ===');
    const fallbackResult = await client.analyze({
      content: 'Amazing product launch!',
      imageUrl: 'https://internal-server.local/image.png', // Will fail SSRF check
      platform: 'linkedin'
    }).catch(async (error) => {
      if (error.code === 'security_violation') {
        console.log('Security violation detected, falling back to text-only');
        return client.analyzeText('Amazing product launch!', 'linkedin');
      }
      throw error;
    });
    console.log('Fallback result score:', fallbackResult.analysis.score);

    // Example 8: Advanced trait analysis
    console.log('\n=== Example 8: Trait Analysis ===');
    const traitResult = await client.analyze({
      content: 'Excited to share our breakthrough in quantum computing! This changes everything.',
      imageUrl: 'https://example.com/quantum-chip.jpg',
      platform: 'x'
    });

    const traits = SparklineClient.getDominantTraits(traitResult);
    console.log('Dominant traits:');
    traits.forEach(trait => {
      console.log(`  - ${trait.trait}: ${trait.score} (${trait.category})`);
    });
    console.log('Virality score:', traitResult.analysis_traits?.virality_score);

  } catch (error) {
    console.error('Example failed:', error.message);
  }
}

// ============================================================================
// REACT/NEXT.JS HOOK EXAMPLE
// ============================================================================

/**
 * React hook for Sparkline analysis (if using React)
 *
 * Usage:
 * const { analyze, loading, error, result } = useSparkline(apiKey);
 */
function useSparkline(apiKey) {
  const [loading, setLoading] = React.useState(false);
  const [error, setError] = React.useState(null);
  const [result, setResult] = React.useState(null);

  const client = React.useMemo(
    () => new SparklineClient(apiKey),
    [apiKey]
  );

  const analyze = React.useCallback(async (params) => {
    setLoading(true);
    setError(null);

    try {
      const data = await client.analyze(params);
      setResult(data);
      return data;
    } catch (err) {
      setError(err);
      throw err;
    } finally {
      setLoading(false);
    }
  }, [client]);

  return { analyze, loading, error, result };
}

// ============================================================================
// EXPRESS.JS MIDDLEWARE EXAMPLE
// ============================================================================

/**
 * Express middleware for content validation using Sparkline
 */
function sparklineValidation(apiKey) {
  const client = new SparklineClient(apiKey);

  return async (req, res, next) => {
    try {
      // Extract content from request
      const { content, image_url, platform } = req.body;

      // Analyze with Sparkline
      const result = await client.analyze({
        content,
        imageUrl: image_url,
        platform: platform || 'x'
      });

      // Attach results to request
      req.sparklineAnalysis = result;

      // Check if content should be posted
      if (!SparklineClient.shouldPost(result)) {
        return res.status(400).json({
          error: 'Content does not meet quality standards',
          recommendation: result.analysis.decision_label,
          score: result.analysis.score
        });
      }

      next();
    } catch (error) {
      console.error('Sparkline validation error:', error);
      // Continue without validation on error (optional)
      next();
    }
  };
}

// Export for use as module
module.exports = {
  SparklineClient,
  useSparkline,
  sparklineValidation,
  runExamples
};

// Run examples if executed directly
if (require.main === module) {
  runExamples().catch(console.error);
}