# Building the Observability System: A Comprehensive Guide

## Overview

This document explains how we built a comprehensive observability system for the Student Marks API application. The system implements the three pillars of observability: **Logging**, **Metrics**, and **Distributed Tracing**, integrated with modern observability tools.

## Architecture Overview

```
┌─────────────────┐    ┌─────────────────┐    ┌─────────────────┐
│   Application  │    │   Observability │    │   Visualization │
│   (Backend)    │───▶│   Stack         │───▶│   (Grafana)     │
└─────────────────┘    └─────────────────┘    └─────────────────┘
         │                       │                       │
         ▼                       ▼                       ▼
┌─────────────────┐    ┌─────────────────┐    ┌─────────────────┐
│   Logs         │    │   Metrics       │    │   Traces        │
│   (Winston)    │    │   (Prometheus)  │    │   (Jaeger)      │
└─────────────────┘    └─────────────────┘    └─────────────────┘
```

## 1. Logging System (First Pillar)

### 1.1 Core Infrastructure

**File:** `backend/logger.js`

We implemented structured logging using **Winston**, a popular Node.js logging library:

```javascript
const winston = require('winston');

// Custom format for structured logging
const logFormat = winston.format.combine(
  winston.format.timestamp(),
  winston.format.errors({ stack: true }),
  winston.format.json()
);

// Logger configuration
const logger = winston.createLogger({
  level: 'info',
  format: logFormat,
  defaultMeta: { service: 'student-marks-api' },
  transports: [
    new winston.transports.File({ 
      filename: 'logs/app.log',
      maxsize: 10485760, // 10MB
      maxFiles: 3
    }),
  ],
});
```

**Key Features:**
- **Structured JSON Logging**: All logs in JSON format for easy parsing
- **Timestamp Integration**: ISO timestamps for every log entry
- **Error Stack Traces**: Full error details for debugging
- **Service Identification**: All logs tagged with service name
- **File Rotation**: Automatic log rotation (10MB max, 3 files)

### 1.2 Helper Functions

```javascript
const logInfo = (message, meta = {}) => {
  logger.info(message, meta);
};

const logError = (message, error = null, meta = {}) => {
  if (error) {
    meta.error = {
      message: error.message,
      stack: error.stack,
      name: error.name
    };
  }
  logger.error(message, meta);
};

const logWarn = (message, meta = {}) => {
  logger.warn(message, meta);
};

const logDebug = (message, meta = {}) => {
  logger.debug(message, meta);
};
```

### 1.3 Integration Points

**HTTP Request Logging:**
```javascript
// In backend/index.js
res.on('finish', () => {
  logInfo('HTTP Request Completed', {
    method: req.method,
    url: req.url,
    statusCode: res.statusCode,
    duration: duration,
    userAgent: req.get('User-Agent')
  });
});
```

**Authentication Logging:**
```javascript
// In backend/routes/auth.js
logInfo('Login attempt', {
  username: username,
  service: 'student-marks-api'
});

logInfo('User logged in successfully', {
  username: username,
  role: user.role,
  service: 'student-marks-api'
});
```

**GraphQL Operation Logging:**
```javascript
// In backend/graphql/resolvers.js
logInfo('Students retrieved successfully', { 
  count: result.length, 
  user: user.username 
});

logWarn('Unauthorized access attempt to getStudents', { 
  user: user?.username 
});
```

## 2. Metrics System (Second Pillar)

### 2.1 Core Infrastructure

**File:** `backend/metrics.js`

We implemented metrics collection using **Prometheus client library**:

```javascript
const promClient = require('prom-client');

// Create a Registry to register the metrics
const register = new promClient.Registry();

// Enable the collection of default metrics
promClient.collectDefaultMetrics({ register });

// Custom metrics
const httpRequestDuration = new promClient.Histogram({
  name: 'http_request_duration_seconds',
  help: 'Duration of HTTP requests in seconds',
  labelNames: ['method', 'route', 'status_code'],
  buckets: [0.05, 0.1, 0.25, 0.5, 0.75, 1, 1.5, 2, 2.5, 3, 3.5, 4, 4.5, 5, 5.5, 6, 7, 8, 10]
});

const httpRequestTotal = new promClient.Counter({
  name: 'http_requests_total',
  help: 'Total number of HTTP requests',
  labelNames: ['method', 'route', 'status_code']
});

const loginAttempts = new promClient.Counter({
  name: 'login_attempts_total',
  help: 'Total number of login attempts',
  labelNames: ['status', 'username']
});

const graphqlQueries = new promClient.Counter({
  name: 'graphql_queries_total',
  help: 'Total number of GraphQL queries',
  labelNames: ['operation', 'status']
});
```

### 2.2 Metrics Collection

**HTTP Request Metrics:**
```javascript
// In backend/index.js
app.use(async (req, res, next) => {
  const start = Date.now();
  
  res.on('finish', () => {
    const duration = (Date.now() - start) / 1000;
    
    // Record request duration
    httpRequestDuration
      .labels(req.method, req.route?.path || req.url, res.statusCode)
      .observe(duration);
    
    // Record request count
    httpRequestTotal
      .labels(req.method, req.route?.path || req.url, res.statusCode)
      .inc();
  });
});
```

**GraphQL Metrics:**
```javascript
// Apollo Server plugin
plugins: [
  {
    requestDidStart() {
      return {
        willSendResponse(requestContext) {
          const { request, response } = requestContext;
          
          // Record GraphQL metrics
          graphqlQueries
            .labels(request.operationName || 'anonymous', response.errors ? 'error' : 'success')
            .inc();
        }
      };
    }
  }
]
```

### 2.3 Metrics Endpoint

```javascript
// Metrics endpoint for Prometheus
app.get('/metrics', async (req, res) => {
  try {
    res.set('Content-Type', register.contentType);
    res.end(await register.metrics());
  } catch (error) {
    logError('Error serving metrics', error);
    res.status(500).end();
  }
});
```

**Available at:** `http://localhost:5002/metrics`

## 3. Distributed Tracing System (Third Pillar)

### 3.1 OpenTelemetry SDK Configuration

**File:** `backend/otel.js`

We implemented distributed tracing using **OpenTelemetry**:

```javascript
const { NodeSDK } = require('@opentelemetry/sdk-node');
const { getNodeAutoInstrumentations } = require('@opentelemetry/auto-instrumentations-node');
const { JaegerExporter } = require('@opentelemetry/exporter-jaeger');
const { BatchSpanProcessor } = require('@opentelemetry/sdk-trace-base');

const initOpenTelemetry = () => {
  // Configure Jaeger HTTP exporter
  const jaegerExporter = new JaegerExporter({
    endpoint: 'http://localhost:14268/api/traces',
  });

  // Create resource with service information
  const resource = resourceFromAttributes({
    [SemanticResourceAttributes.SERVICE_NAME]: 'student-marks-api',
    [SemanticResourceAttributes.SERVICE_VERSION]: '1.0.0',
    [SemanticResourceAttributes.DEPLOYMENT_ENVIRONMENT]: 'development',
  });

  // Create and configure tracer provider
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
        '@opentelemetry/instrumentation-http': {
          ignoreIncomingPaths: ['/health', '/metrics'],
        },
        '@opentelemetry/instrumentation-express': { enabled: true },
        '@opentelemetry/instrumentation-mongodb': { enabled: true },
        '@opentelemetry/instrumentation-graphql': { enabled: true },
      }),
    ],
  });

  sdk.start();
};
```

### 3.2 Tracing Helper Functions

**File:** `backend/tracing.js`

```javascript
const { trace, context, SpanStatusCode } = require('@opentelemetry/api');
const tracer = trace.getTracer('student-marks-api');

// Helper function to create spans
const createSpan = (name, attributes = {}) => {
  return tracer.startSpan(name, { attributes });
};

// Helper function to add events to spans
const addSpanEvent = (span, name, attributes = {}) => {
  if (span && span.addEvent) {
    span.addEvent(name, attributes);
  }
};

// Helper function to set span attributes
const setSpanAttributes = (span, attributes = {}) => {
  if (span && span.setAttributes) {
    span.setAttributes(attributes);
  }
};

// Helper function to set span status
const setSpanStatus = (span, code, message = '') => {
  if (span && span.setStatus) {
    span.setStatus({ code, message });
  }
};
```

### 3.3 HTTP Request Tracing

```javascript
// In backend/index.js
app.use(async (req, res, next) => {
  const start = Date.now();
  
  // Create span for request tracing
  const span = createSpan('http_request', {
    'http.method': req.method,
    'http.url': req.url,
    'http.user_agent': req.get('User-Agent')
  });

  // Add request to span context
  req.span = span;

  res.on('finish', () => {
    const duration = (Date.now() - start) / 1000;
    
    // Set span attributes
    setSpanAttributes(span, {
      'http.status_code': res.statusCode,
      'http.response_time': duration,
      'http.route': req.route?.path || req.url
    });

    // Set span status based on response
    if (res.statusCode >= 400) {
      setSpanStatus(span, SpanStatusCode.ERROR, `HTTP ${res.statusCode}`);
    } else {
      setSpanStatus(span, SpanStatusCode.OK);
    }

    // Add span event
    addSpanEvent(span, 'request_completed', {
      status_code: res.statusCode,
      duration: duration
    });

    span.end();
  });

  next();
});
```

### 3.4 GraphQL Operation Tracing

```javascript
// In backend/graphql/resolvers.js
getStudents: async (_, __, { db, user }) => {
  const span = createSpan('getStudents', { user_role: user?.role });
  
  try {
    if (!user || !['admin', 'teacher'].includes(user.role)) {
      logWarn('Unauthorized access attempt to getStudents', { user: user?.username });
      throw new Error('Unauthorized');
    }
    
    const students = await db.collection('students').find().toArray();
    const result = students.map(s => ({ 
      id: s._id.toString(), 
      name: s.name, 
      rollNumber: s.rollNumber 
    }));
    
    addSpanEvent(span, 'students_retrieved', { count: result.length });
    logInfo('Students retrieved successfully', { count: result.length, user: user.username });
    
    span.end();
    return result;
  } catch (error) {
    logError('Error retrieving students', error, { user: user?.username });
    span.end();
    throw error;
  }
}
```

## 4. Observability Stack Setup

### 4.1 Docker Compose Configuration

**File:** `docker-compose.observability.yml`

```yaml
version: '3.8'

services:
  # Prometheus for metrics collection
  prometheus:
    image: prom/prometheus:latest
    container_name: prometheus
    ports:
      - "9091:9090"
    volumes:
      - ./observability/prometheus/prometheus.yml:/etc/prometheus/prometheus.yml
      - prometheus_data:/prometheus
    restart: unless-stopped

  # Grafana for visualization
  grafana:
    image: grafana/grafana:latest
    container_name: grafana
    ports:
      - "3003:3000"
    environment:
      - GF_SECURITY_ADMIN_USER=admin
      - GF_SECURITY_ADMIN_PASSWORD=admin123
    volumes:
      - grafana_data:/var/lib/grafana
      - ./observability/grafana/provisioning:/etc/grafana/provisioning
    depends_on:
      - prometheus
      - loki

  # Loki for log aggregation
  loki:
    image: grafana/loki:2.9.0
    container_name: loki
    ports:
      - "3100:3100"
    volumes:
      - ./observability/loki/loki-config.yml:/etc/loki/loki-config.yml
      - loki_data:/loki
    restart: unless-stopped

  # Promtail for log collection
  promtail:
    image: grafana/promtail:latest
    container_name: promtail
    volumes:
      - ./observability/promtail/promtail-config.yml:/etc/promtail/config.yml
      - ./backend/logs:/app/backend/logs
      - ./frontend/logs:/app/frontend/logs
    depends_on:
      - loki

  # Jaeger for distributed tracing
  jaeger:
    image: jaegertracing/all-in-one:latest
    container_name: jaeger
    ports:
      - "16687:16686"  # Web UI
      - "14268:14268"  # HTTP collector
      - "14250:14250"  # gRPC collector
      - "4317:4317"    # OTLP gRPC
      - "4318:4318"    # OTLP HTTP
    environment:
      - COLLECTOR_OTLP_ENABLED=true
    restart: unless-stopped

volumes:
  prometheus_data:
  grafana_data:
  loki_data:
```

### 4.2 Prometheus Configuration

**File:** `observability/prometheus/prometheus.yml`

```yaml
global:
  scrape_interval: 15s
  evaluation_interval: 15s

scrape_configs:
  # Prometheus itself
  - job_name: 'prometheus'
    static_configs:
      - targets: ['localhost:9091']

  # Backend API metrics
  - job_name: 'backend-api'
    static_configs:
      - targets: ['172.27.0.1:5002']
    metrics_path: '/metrics'
    scrape_interval: 10s

  # Node.js application metrics
  - job_name: 'nodejs-app'
    static_configs:
      - targets: ['172.27.0.1:5002']
    metrics_path: '/metrics'
    scrape_interval: 10s
```

## 5. Testing and Validation

### 5.1 Metrics Testing

**File:** `backend/metrics-spike-test.js`

```javascript
const axios = require('axios');

async function testMetricsSpikes() {
  console.log('📊 Testing metrics endpoint spikes for Prometheus visibility...\n');
  
  // Test 1: Normal requests
  console.log('1️⃣ Normal requests (should be fast)...');
  for (let i = 1; i <= 5; i++) {
    const start = Date.now();
    try {
      await axios.get(`${BASE_URL}/metrics`);
      const latency = Date.now() - start;
      console.log(`   ✅ Request ${i}: ${latency}ms`);
    } catch (error) {
      console.log(`   ❌ Request ${i}: ${error.message}`);
    }
  }
  
  // Test 2: Create a spike with concurrent requests
  console.log('\n2️⃣ Creating latency spike with concurrent requests...');
  const concurrentRequests = 20;
  const promises = [];
  
  for (let i = 0; i < concurrentRequests; i++) {
    promises.push(
      axios.get(`${BASE_URL}/metrics`).then(response => {
        return { success: true, id: i + 1 };
      }).catch(error => {
        return { success: false, id: i + 1, error: error.message };
      })
    );
  }
  
  const results = await Promise.all(promises);
  const successful = results.filter(r => r.success).length;
  console.log(`   📊 ${successful}/${concurrentRequests} requests completed successfully`);
}
```

### 5.2 Request Rate Testing

**File:** `backend/test-requestRate.js`

```javascript
async function testRequestRate() {
  console.log('📊 Testing request rate and throughput...\n');
  
  const testScenarios = [
    { name: 'Low Load', requestsPerSecond: 5, duration: 10 },
    { name: 'Medium Load', requestsPerSecond: 20, duration: 10 },
    { name: 'High Load', requestsPerSecond: 50, duration: 10 },
    { name: 'Sustained Load', requestsPerSecond: 30, duration: 30 }
  ];

  for (const scenario of testScenarios) {
    console.log(`\n🚀 ${scenario.name}: ${scenario.requestsPerSecond} RPS for ${scenario.duration} seconds`);
    
    // Execute requests with rate limiting
    const results = await executeWithRateLimit(requests, scenario.requestsPerSecond);
    
    // Calculate and display statistics
    const successful = results.filter(r => r.success).length;
    const latencies = results.filter(r => r.success).map(r => r.latency);
    const avgLatency = latencies.length > 0 ? 
      latencies.reduce((sum, lat) => sum + lat, 0) / latencies.length : 0;
    
    console.log(`   📊 Results:`);
    console.log(`      ✅ Successful: ${successful}/${totalRequests}`);
    console.log(`      ⏱️  Average latency: ${avgLatency.toFixed(2)}ms`);
  }
}
```

## 6. Dashboard Configuration

### 6.1 Grafana Dashboards

**APM Dashboard:** Application performance monitoring
**Simple Latency Dashboard:** Response time analysis
**Trace Visualization Dashboard:** Distributed tracing correlation

### 6.2 Dashboard Configuration

**File:** `observability-dashboards-config.json`

Contains pre-configured dashboard definitions for:
- Request rate monitoring
- Latency distribution analysis
- Error rate tracking
- GraphQL operation monitoring
- User activity patterns

## 7. Integration and Correlation

### 7.1 Three Pillars Working Together

1. **Logs** provide detailed event information
2. **Metrics** give quantitative performance data
3. **Traces** show request flow and dependencies

### 7.2 Correlation Through Trace IDs

```javascript
// Logs include trace context
logInfo('User logged in successfully', {
  username: username,
  role: user.role,
  service: 'student-marks-api',
  span_id: span.spanContext().spanId,
  trace_id: span.spanContext().traceId
});
```

### 7.3 Unified Observability

- **Prometheus** scrapes metrics from `/metrics` endpoint
- **Loki** collects logs via Promtail
- **Jaeger** receives traces via OpenTelemetry
- **Grafana** visualizes all three data sources

## 8. Deployment and Operation

### 8.1 Starting the System

```bash
# Start the observability stack
docker-compose -f docker-compose.observability.yml up -d

# Start the backend application
cd backend
npm start
```

### 8.2 Access Points

- **Grafana UI:** http://localhost:3003 (admin/admin123)
- **Prometheus:** http://localhost:9091
- **Jaeger UI:** http://localhost:16687
- **Loki:** http://localhost:3100
- **Application:** http://localhost:5002
- **Metrics:** http://localhost:5002/metrics

### 8.3 Health Checks

```bash
# Check application health
curl http://localhost:5002/health

# Check metrics endpoint
curl http://localhost:5002/metrics

# Check observability services
docker-compose -f docker-compose.observability.yml ps
```

## 9. Best Practices Implemented

### 9.1 Logging Best Practices

- **Structured Logging**: JSON format for easy parsing
- **Context Enrichment**: User, role, and operation context
- **Error Handling**: Full stack traces and error details
- **Performance**: File rotation and size limits

### 9.2 Metrics Best Practices

- **Labeling Strategy**: Meaningful dimensions for analysis
- **Histogram Buckets**: Optimized for expected latency ranges
- **Default Metrics**: Automatic Node.js runtime monitoring
- **Custom Metrics**: Business-specific measurements

### 9.3 Tracing Best Practices

- **Auto-instrumentation**: Zero-config for common operations
- **Custom Spans**: Business logic instrumentation
- **Context Propagation**: User and operation context
- **Performance**: Batch processing and efficient exporters

## 10. Monitoring and Alerting

### 10.1 Key Metrics to Monitor

- **Request Rate**: `rate(http_requests_total[5m])`
- **Error Rate**: `rate(http_requests_total{status_code=~"5.."}[5m])`
- **95th Percentile Latency**: `histogram_quantile(0.95, sum(rate(http_request_duration_seconds_bucket[5m])) by (le))`
- **Login Success Rate**: `rate(login_attempts_total{status="success"}[5m]) / rate(login_attempts_total[5m])`

### 10.2 Alerting Rules

```yaml
# Example Prometheus alerting rules
groups:
  - name: application_alerts
    rules:
      - alert: HighErrorRate
        expr: rate(http_requests_total{status_code=~"5.."}[5m]) > 0.1
        for: 2m
        labels:
          severity: warning
        annotations:
          summary: "High error rate detected"
          description: "Error rate is {{ $value }} errors per second"

      - alert: HighLatency
        expr: histogram_quantile(0.95, sum(rate(http_request_duration_seconds_bucket[5m])) by (le)) > 2
        for: 2m
        labels:
          severity: warning
        annotations:
          summary: "High latency detected"
          description: "95th percentile latency is {{ $value }} seconds"
```

## 11. Troubleshooting

### 11.1 Common Issues

1. **Traces not appearing in Jaeger**: Check port mappings and collector endpoints
2. **Metrics not showing in Prometheus**: Verify scrape configuration and network access
3. **Logs not appearing in Loki**: Check Promtail configuration and file permissions
4. **High memory usage**: Monitor OpenTelemetry batch processing and adjust settings

### 11.2 Debug Commands

```bash
# Check OpenTelemetry initialization
curl http://localhost:5002/health

# Verify metrics endpoint
curl http://localhost:5002/metrics

# Check Jaeger collector
curl http://localhost:14268/api/traces

# Test Prometheus scraping
curl http://localhost:9091/api/v1/targets
```

## 12. Future Enhancements

### 12.1 Planned Improvements

- **Alerting Integration**: PagerDuty, Slack, or email notifications
- **Custom Dashboards**: Business-specific visualizations
- **Performance Optimization**: OpenTelemetry sampling and filtering
- **Security**: Authentication for observability endpoints

### 12.2 Scalability Considerations

- **Horizontal Scaling**: Multiple application instances
- **Data Retention**: Long-term storage for metrics and logs
- **High Availability**: Redundant observability infrastructure
- **Performance**: Optimized scraping intervals and batch sizes

## Conclusion

This observability system provides comprehensive visibility into the Student Marks API application through:

1. **Structured logging** with Winston for detailed event tracking
2. **Metrics collection** with Prometheus for performance monitoring
3. **Distributed tracing** with OpenTelemetry and Jaeger for request flow analysis
4. **Unified visualization** with Grafana for comprehensive monitoring
5. **Automated testing** for validation and performance verification

The system follows industry best practices and provides a solid foundation for production monitoring, debugging, and performance optimization. By implementing all three pillars of observability, we can effectively monitor, troubleshoot, and optimize the application's performance and reliability.
