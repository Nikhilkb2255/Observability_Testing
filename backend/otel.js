const { NodeSDK } = require('@opentelemetry/sdk-node');
const { getNodeAutoInstrumentations } = require('@opentelemetry/auto-instrumentations-node');
const { JaegerExporter } = require('@opentelemetry/exporter-jaeger');
const { BatchSpanProcessor } = require('@opentelemetry/sdk-trace-base');
const { NodeTracerProvider } = require('@opentelemetry/sdk-trace-node');
const { trace } = require('@opentelemetry/api');
const { resourceFromAttributes } = require('@opentelemetry/resources');
const { SemanticResourceAttributes } = require('@opentelemetry/semantic-conventions');

// Initialize OpenTelemetry SDK
const initOpenTelemetry = () => {
  try {
    // Configure Jaeger HTTP exporter to send to Jaeger
    const jaegerExporter = new JaegerExporter({
      endpoint: 'http://localhost:14268/api/traces', // Jaeger's HTTP collector endpoint
    });

    // Create resource with service information
    const resource = resourceFromAttributes({
      [SemanticResourceAttributes.SERVICE_NAME]: process.env.OTEL_SERVICE_NAME || 'student-marks-api',
      [SemanticResourceAttributes.SERVICE_VERSION]: process.env.OTEL_SERVICE_VERSION || '1.0.0',
      [SemanticResourceAttributes.DEPLOYMENT_ENVIRONMENT]: process.env.NODE_ENV || 'development',
    });

    // Create and configure tracer provider with span processors
    const tracerProvider = new NodeTracerProvider({
      resource: resource,
      spanProcessors: [new BatchSpanProcessor(jaegerExporter)]
    });

    // Register the tracer provider globally
    tracerProvider.register();

    // Create SDK instance with instrumentations
    const sdk = new NodeSDK({
      instrumentations: [
        getNodeAutoInstrumentations({
          // Enable specific instrumentations
          '@opentelemetry/instrumentation-http': {
            ignoreIncomingPaths: ['/health', '/metrics'],
          },
          '@opentelemetry/instrumentation-express': {
            enabled: true,
          },
          '@opentelemetry/instrumentation-mongodb': {
            enabled: true,
          },
          '@opentelemetry/instrumentation-graphql': {
            enabled: true,
          },
        }),
      ],
    });

    // Initialize the SDK
    sdk.start();
    console.log('🚀 OpenTelemetry SDK initialized successfully');
    console.log(`📊 Traces will be sent to Jaeger HTTP endpoint: http://localhost:14268/api/traces`);
    console.log(`🔍 Jaeger UI available at: http://localhost:16687`);
    console.log(`🏷️  Service name: ${process.env.OTEL_SERVICE_NAME || 'student-marks-api'}`);
    console.log(`🔧 Using Jaeger HTTP exporter configuration`);

    // Test that the tracer is working
    const testTracer = trace.getTracer('test');
    const testSpan = testTracer.startSpan('initialization-test');
    testSpan.setAttributes({ 'test.phase': 'initialization' });
    testSpan.end();
    console.log('✅ Test span created successfully');

    // Graceful shutdown
    const shutdown = () => {
      sdk.shutdown()
        .then(() => {
          console.log('🛑 OpenTelemetry SDK shut down successfully');
          process.exit(0);
        })
        .catch((error) => {
          console.error('❌ Error shutting down OpenTelemetry SDK:', error);
          process.exit(1);
        });
    };

    // Handle shutdown signals
    process.on('SIGTERM', shutdown);
    process.on('SIGINT', shutdown);

    return sdk;
  } catch (error) {
    console.error('❌ Error creating OpenTelemetry SDK:', error);
    throw error;
  }
};

module.exports = { initOpenTelemetry };
