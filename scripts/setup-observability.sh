#!/bin/bash

# 🚀 Observability Automation Setup Script
# This script automates the complete observability setup for Node.js applications

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Configuration
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(dirname "$SCRIPT_DIR")"
OBSERVABILITY_DIR="$PROJECT_ROOT/observability"
BACKEND_DIR="$PROJECT_ROOT/backend"
FRONTEND_DIR="$PROJECT_ROOT/frontend"

# Default values
ENVIRONMENT="development"
SERVICE_NAME="student-marks-api"
ADMIN_PASSWORD="admin123"
PROMETHEUS_PORT="9091"
GRAFANA_PORT="3003"
LOKI_PORT="3100"
JAEGER_PORT="16687"

# Function to print colored output
print_status() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

print_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1"
}

print_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

print_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

# Function to check if command exists
command_exists() {
    command -v "$1" >/dev/null 2>&1
}

# Function to check prerequisites
check_prerequisites() {
    print_status "Checking prerequisites..."
    
    local missing_deps=()
    
    if ! command_exists docker; then
        missing_deps+=("docker")
    fi
    
    if ! command_exists docker-compose; then
        missing_deps+=("docker-compose")
    fi
    
    if ! command_exists node; then
        missing_deps+=("node")
    fi
    
    if ! command_exists npm; then
        missing_deps+=("npm")
    fi
    
    if [ ${#missing_deps[@]} -ne 0 ]; then
        print_error "Missing dependencies: ${missing_deps[*]}"
        print_error "Please install the missing dependencies and try again."
        exit 1
    fi
    
    print_success "All prerequisites are installed"
}

# Function to detect project type
detect_project_type() {
    print_status "Detecting project type..."
    
    local project_type="unknown"
    
    if [ -f "$BACKEND_DIR/package.json" ]; then
        if grep -q "express" "$BACKEND_DIR/package.json"; then
            project_type="nodejs-express"
        elif grep -q "fastify" "$BACKEND_DIR/package.json"; then
            project_type="nodejs-fastify"
        else
            project_type="nodejs"
        fi
    fi
    
    if [ -f "$FRONTEND_DIR/package.json" ]; then
        if grep -q "react" "$FRONTEND_DIR/package.json"; then
            project_type="${project_type}-react"
        elif grep -q "vue" "$FRONTEND_DIR/package.json"; then
            project_type="${project_type}-vue"
        elif grep -q "angular" "$FRONTEND_DIR/package.json"; then
            project_type="${project_type}-angular"
        fi
    fi
    
    print_success "Detected project type: $project_type"
    echo "$project_type"
}

# Function to detect database
detect_database() {
    print_status "Detecting database..."
    
    local database="unknown"
    
    if [ -f "$BACKEND_DIR/package.json" ]; then
        if grep -q "mongodb" "$BACKEND_DIR/package.json"; then
            database="mongodb"
        elif grep -q "pg" "$BACKEND_DIR/package.json"; then
            database="postgresql"
        elif grep -q "mysql" "$BACKEND_DIR/package.json"; then
            database="mysql"
        fi
    fi
    
    print_success "Detected database: $database"
    echo "$database"
}

# Function to detect ports
detect_ports() {
    print_status "Detecting application ports..."
    
    local backend_port="5002"
    local frontend_port="3002"
    
    # Check backend port from package.json scripts or environment
    if [ -f "$BACKEND_DIR/package.json" ]; then
        if grep -q "PORT" "$BACKEND_DIR/package.json"; then
            backend_port=$(grep -o 'PORT=[0-9]*' "$BACKEND_DIR/package.json" | cut -d'=' -f2 || echo "5002")
        fi
    fi
    
    # Check frontend port
    if [ -f "$FRONTEND_DIR/package.json" ]; then
        if grep -q "PORT" "$FRONTEND_DIR/package.json"; then
            frontend_port=$(grep -o 'PORT=[0-9]*' "$FRONTEND_DIR/package.json" | cut -d'=' -f2 || echo "3002")
        fi
    fi
    
    print_success "Detected ports - Backend: $backend_port, Frontend: $frontend_port"
    echo "$backend_port:$frontend_port"
}

# Function to install observability dependencies
install_dependencies() {
    local project_type="$1"
    
    print_status "Installing observability dependencies..."
    
    # Backend dependencies
    if [ -d "$BACKEND_DIR" ]; then
        cd "$BACKEND_DIR"
        
        # Install OpenTelemetry dependencies
        npm install --save @opentelemetry/api@^1.9.0
        npm install --save @opentelemetry/auto-instrumentations-node@^0.62.1
        npm install --save @opentelemetry/exporter-jaeger@^2.0.1
        npm install --save @opentelemetry/exporter-trace-otlp-grpc@^0.203.0
        npm install --save @opentelemetry/exporter-trace-otlp-http@^0.203.0
        npm install --save @opentelemetry/instrumentation@^0.203.0
        npm install --save @opentelemetry/instrumentation-express@^0.35.0
        npm install --save @opentelemetry/instrumentation-http@^0.50.0
        npm install --save @opentelemetry/resources@^2.0.1
        npm install --save @opentelemetry/sdk-node@^0.203.0
        npm install --save @opentelemetry/sdk-trace-base@^2.0.1
        npm install --save @opentelemetry/semantic-conventions@^1.36.0
        
        # Install Prometheus client
        npm install --save prom-client@^15.1.3
        
        # Install Winston for logging
        npm install --save winston@^3.17.0
        
        print_success "Backend observability dependencies installed"
    fi
    
    # Frontend dependencies (if React)
    if [ -d "$FRONTEND_DIR" ] && [[ "$project_type" == *"react"* ]]; then
        cd "$FRONTEND_DIR"
        
        # Install OpenTelemetry for frontend
        npm install --save @opentelemetry/api@^1.9.0
        npm install --save @opentelemetry/auto-instrumentations-web@^0.62.1
        npm install --save @opentelemetry/exporter-trace-otlp-http@^0.203.0
        npm install --save @opentelemetry/instrumentation@^0.203.0
        npm install --save @opentelemetry/instrumentation-fetch@^0.50.0
        npm install --save @opentelemetry/instrumentation-user-interaction@^0.50.0
        npm install --save @opentelemetry/instrumentation-document-load@^0.50.0
        npm install --save @opentelemetry/sdk-trace-web@^0.203.0
        npm install --save @opentelemetry/semantic-conventions@^1.36.0
        
        print_success "Frontend observability dependencies installed"
    fi
    
    cd "$PROJECT_ROOT"
}

# Function to generate Docker Compose configuration
generate_docker_compose() {
    local backend_port="$1"
    local frontend_port="$2"
    
    print_status "Generating Docker Compose configuration..."
    
    cat > "$PROJECT_ROOT/docker-compose.observability.yml" << EOF
version: '3.8'

services:
  # Prometheus for metrics collection
  prometheus:
    image: prom/prometheus:latest
    container_name: prometheus
    ports:
      - "$PROMETHEUS_PORT:9090"
    volumes:
      - ./observability/prometheus/prometheus.yml:/etc/prometheus/prometheus.yml
      - prometheus_data:/prometheus
    command:
      - '--config.file=/etc/prometheus/prometheus.yml'
      - '--storage.tsdb.path=/prometheus'
      - '--web.console.libraries=/etc/prometheus/console_libraries'
      - '--web.console.templates=/etc/prometheus/consoles'
      - '--storage.tsdb.retention.time=200h'
      - '--web.enable-lifecycle'
    restart: unless-stopped
    extra_hosts:
      - "host.docker.internal:host-gateway"

  # Grafana for visualization
  grafana:
    image: grafana/grafana:latest
    container_name: grafana
    ports:
      - "$GRAFANA_PORT:3000"
    environment:
      - GF_SECURITY_ADMIN_USER=admin
      - GF_SECURITY_ADMIN_PASSWORD=$ADMIN_PASSWORD
      - GF_USERS_ALLOW_SIGN_UP=false
    volumes:
      - grafana_data:/var/lib/grafana
      - ./observability/grafana/provisioning:/etc/grafana/provisioning
      - ./observability/grafana/dashboards:/var/lib/grafana/dashboards
    restart: unless-stopped
    depends_on:
      - prometheus
      - loki
    extra_hosts:
      - "host.docker.internal:host-gateway"

  # Loki for log aggregation
  loki:
    image: grafana/loki:2.9.0
    container_name: loki
    ports:
      - "$LOKI_PORT:3100"
    volumes:
      - ./observability/loki/loki-config.yml:/etc/loki/loki-config.yml
      - loki_data:/loki
    command: ["-config.file=/etc/loki/loki-config.yml"]
    restart: unless-stopped

  # Promtail for log collection
  promtail:
    image: grafana/promtail:latest
    container_name: promtail
    volumes:
      - ./observability/promtail/promtail-config.yml:/etc/promtail/config.yml
      - ./backend/logs:/app/backend/logs
      - ./frontend/logs:/app/frontend/logs
    command: ["-config.file=/etc/promtail/config.yml"]
    restart: unless-stopped
    depends_on:
      - loki

  # Jaeger for distributed tracing
  jaeger:
    image: jaegertracing/all-in-one:latest
    container_name: jaeger
    ports:
      - "$JAEGER_PORT:16686"  # Web UI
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
EOF
    
    print_success "Docker Compose configuration generated"
}

# Function to generate Prometheus configuration
generate_prometheus_config() {
    local backend_port="$1"
    local frontend_port="$2"
    
    print_status "Generating Prometheus configuration..."
    
    mkdir -p "$OBSERVABILITY_DIR/prometheus"
    
    cat > "$OBSERVABILITY_DIR/prometheus/prometheus.yml" << EOF
global:
  scrape_interval: 15s
  evaluation_interval: 15s

rule_files:
  # - "first_rules.yml"
  # - "second_rules.yml"

scrape_configs:
  # Prometheus itself
  - job_name: 'prometheus'
    static_configs:
      - targets: ['localhost:$PROMETHEUS_PORT']

  # Backend API metrics
  - job_name: 'backend-api'
    static_configs:
      - targets: ['host.docker.internal:$backend_port']
    metrics_path: '/metrics'
    scrape_interval: 2s

  # Frontend metrics (if we add a metrics endpoint)
  - job_name: 'frontend'
    static_configs:
      - targets: ['host.docker.internal:$frontend_port']
    metrics_path: '/metrics'
    scrape_interval: 10s

  # Node.js application metrics
  - job_name: 'nodejs-app'
    static_configs:
      - targets: ['host.docker.internal:$backend_port']
    metrics_path: '/metrics'
    scrape_interval: 2s
EOF
    
    print_success "Prometheus configuration generated"
}

# Function to generate Grafana datasources configuration
generate_grafana_datasources() {
    print_status "Generating Grafana datasources configuration..."
    
    mkdir -p "$OBSERVABILITY_DIR/grafana/provisioning/datasources"
    
    cat > "$OBSERVABILITY_DIR/grafana/provisioning/datasources/datasources.yml" << EOF
apiVersion: 1

datasources:
  - name: Prometheus
    type: prometheus
    access: proxy
    url: http://prometheus:9090
    isDefault: true
    editable: true

  - name: Loki
    type: loki
    access: proxy
    url: http://loki:3100
    editable: true

  - name: Jaeger
    type: jaeger
    access: proxy
    url: http://jaeger:16686
    editable: true
EOF
    
    print_success "Grafana datasources configuration generated"
}

# Function to generate Loki configuration
generate_loki_config() {
    print_status "Generating Loki configuration..."
    
    mkdir -p "$OBSERVABILITY_DIR/loki"
    
    cat > "$OBSERVABILITY_DIR/loki/loki-config.yml" << EOF
auth_enabled: false

server:
  http_listen_port: 3100

ingester:
  lifecycler:
    address: 127.0.0.1
    ring:
      kvstore:
        store: inmemory
      replication_factor: 1
  chunk_idle_period: 5m
  max_chunk_age: 1h
  chunk_target_size: 1048576
  chunk_retain_period: 30s
  wal:
    enabled: true
    dir: /loki/wal

schema_config:
  configs:
    - from: 2022-01-01
      store: boltdb-shipper
      object_store: filesystem
      schema: v11
      index:
        prefix: index_
        period: 24h

storage_config:
  boltdb_shipper:
    active_index_directory: /loki/index
    cache_location: /loki/cache
    shared_store: filesystem
  filesystem:
    directory: /loki/chunks

compactor:
  working_directory: /loki/compactor
  shared_store: filesystem

limits_config:
  reject_old_samples: true
  reject_old_samples_max_age: 168h
EOF
    
    print_success "Loki configuration generated"
}

# Function to generate Promtail configuration
generate_promtail_config() {
    print_status "Generating Promtail configuration..."
    
    mkdir -p "$OBSERVABILITY_DIR/promtail"
    
    cat > "$OBSERVABILITY_DIR/promtail/promtail-config.yml" << EOF
server:
  http_listen_port: 9080
  grpc_listen_port: 0

positions:
  filename: /tmp/positions.yaml

clients:
  - url: http://loki:3100/loki/api/v1/push

scrape_configs:
  - job_name: backend-logs
    static_configs:
      - targets:
          - localhost
        labels:
          job: backend
          __path__: /app/backend/logs/app.log
    pipeline_stages:
      - json:
          expressions:
            level: level
            message: message
            timestamp: timestamp
            service: service
            component: component
            instance: instance
            environment: environment
      - labels:
          level:
          service:
          component:
          instance:
          environment:

  - job_name: frontend-logs
    static_configs:
      - targets:
          - localhost
        labels:
          job: frontend
          __path__: /app/frontend/logs/*.log
    pipeline_stages:
      - json:
          expressions:
            level: level
            message: message
            timestamp: timestamp
            service: service
            component: component
            instance: instance
            environment: environment
      - labels:
          level:
          service:
          component:
          instance:
          environment:
EOF
    
    print_success "Promtail configuration generated"
}

# Function to setup application instrumentation
setup_instrumentation() {
    local project_type="$1"
    local database="$2"
    
    print_status "Setting up application instrumentation..."
    
    # Create observability directory in backend
    if [ -d "$BACKEND_DIR" ]; then
        mkdir -p "$BACKEND_DIR/observability"
        
        # Generate OpenTelemetry configuration
        cat > "$BACKEND_DIR/observability/otel.js" << 'EOF'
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
EOF
        
        # Generate metrics configuration
        cat > "$BACKEND_DIR/observability/metrics.js" << 'EOF'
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

const activeConnections = new promClient.Gauge({
  name: 'active_connections',
  help: 'Number of active connections'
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

// Register all metrics
register.registerMetric(httpRequestDuration);
register.registerMetric(httpRequestTotal);
register.registerMetric(activeConnections);
register.registerMetric(loginAttempts);
register.registerMetric(graphqlQueries);

module.exports = {
  register,
  httpRequestDuration,
  httpRequestTotal,
  activeConnections,
  loginAttempts,
  graphqlQueries
};
EOF
        
        # Generate logger configuration
        cat > "$BACKEND_DIR/observability/logger.js" << 'EOF'
const winston = require('winston');
const path = require('path');

// Create logs directory if it doesn't exist
const fs = require('fs');
const logsDir = path.join(__dirname, '../logs');
if (!fs.existsSync(logsDir)) {
  fs.mkdirSync(logsDir, { recursive: true });
}

// Create logger instance
const logger = winston.createLogger({
  level: process.env.LOG_LEVEL || 'info',
  format: winston.format.combine(
    winston.format.timestamp(),
    winston.format.errors({ stack: true }),
    winston.format.json()
  ),
  defaultMeta: {
    service: process.env.SERVICE_NAME || 'student-marks-api',
    environment: process.env.NODE_ENV || 'development',
    instance: process.env.HOSTNAME || 'localhost'
  },
  transports: [
    new winston.transports.File({
      filename: path.join(logsDir, 'error.log'),
      level: 'error'
    }),
    new winston.transports.File({
      filename: path.join(logsDir, 'app.log')
    })
  ]
});

// Add console transport in development
if (process.env.NODE_ENV !== 'production') {
  logger.add(new winston.transports.Console({
    format: winston.format.combine(
      winston.format.colorize(),
      winston.format.simple()
    )
  }));
}

// Create specialized loggers
const authLogger = logger.child({ component: 'auth' });
const graphqlLogger = logger.child({ component: 'graphql' });
const databaseLogger = logger.child({ component: 'database' });
const apiLogger = logger.child({ component: 'api' });

// Convenience functions
const logInfo = (message, meta = {}) => logger.info(message, meta);
const logError = (message, meta = {}) => logger.error(message, meta);
const logWarn = (message, meta = {}) => logger.warn(message, meta);
const logDebug = (message, meta = {}) => logger.debug(message, meta);

module.exports = {
  logger,
  authLogger,
  graphqlLogger,
  databaseLogger,
  apiLogger,
  logInfo,
  logError,
  logWarn,
  logDebug
};
EOF
        
        print_success "Backend instrumentation setup completed"
    fi
    
    # Setup frontend instrumentation if React
    if [ -d "$FRONTEND_DIR" ] && [[ "$project_type" == *"react"* ]]; then
        mkdir -p "$FRONTEND_DIR/src/observability"
        
        # Generate frontend observability configuration
        cat > "$FRONTEND_DIR/src/observability/index.js" << 'EOF'
import { WebTracerProvider } from '@opentelemetry/sdk-trace-web';
import { getWebAutoInstrumentations } from '@opentelemetry/auto-instrumentations-web';
import { OTLPTraceExporter } from '@opentelemetry/exporter-trace-otlp-http';
import { Resource } from '@opentelemetry/resources';
import { SemanticResourceAttributes } from '@opentelemetry/semantic-conventions';

// Initialize OpenTelemetry for frontend
const initFrontendObservability = () => {
  try {
    const exporter = new OTLPTraceExporter({
      url: 'http://localhost:4318/v1/traces',
    });

    const provider = new WebTracerProvider({
      resource: new Resource({
        [SemanticResourceAttributes.SERVICE_NAME]: 'student-marks-frontend',
        [SemanticResourceAttributes.SERVICE_VERSION]: '1.0.0',
        [SemanticResourceAttributes.DEPLOYMENT_ENVIRONMENT]: process.env.NODE_ENV || 'development',
      }),
    });

    provider.addSpanProcessor(new BatchSpanProcessor(exporter));

    provider.register();

    const instrumentations = getWebAutoInstrumentations({
      '@opentelemetry/instrumentation-fetch': {
        enabled: true,
      },
      '@opentelemetry/instrumentation-user-interaction': {
        enabled: true,
      },
      '@opentelemetry/instrumentation-document-load': {
        enabled: true,
      },
    });

    instrumentations.forEach(instrumentation => {
      provider.registerInstrumentation(instrumentation);
    });

    console.log('🚀 Frontend OpenTelemetry initialized successfully');
    return provider;
  } catch (error) {
    console.error('❌ Error initializing frontend observability:', error);
    throw error;
  }
};

export { initFrontendObservability };
EOF
        
        print_success "Frontend instrumentation setup completed"
    fi
}

# Function to deploy observability stack
deploy_observability_stack() {
    print_status "Deploying observability stack..."
    
    cd "$PROJECT_ROOT"
    
    # Stop existing containers if running
    docker-compose -f docker-compose.observability.yml down 2>/dev/null || true
    
    # Start the observability stack
    docker-compose -f docker-compose.observability.yml up -d
    
    print_success "Observability stack deployed"
}

# Function to wait for services to be ready
wait_for_services() {
    print_status "Waiting for services to be ready..."
    
    local services=("prometheus:$PROMETHEUS_PORT" "grafana:$GRAFANA_PORT" "loki:$LOKI_PORT" "jaeger:$JAEGER_PORT")
    
    for service in "${services[@]}"; do
        local name=$(echo "$service" | cut -d':' -f1)
        local port=$(echo "$service" | cut -d':' -f2)
        
        print_status "Waiting for $name to be ready..."
        
        local max_attempts=30
        local attempt=1
        
        while [ $attempt -le $max_attempts ]; do
            if curl -s "http://localhost:$port" >/dev/null 2>&1; then
                print_success "$name is ready"
                break
            fi
            
            if [ $attempt -eq $max_attempts ]; then
                print_warning "$name may not be ready yet, but continuing..."
                break
            fi
            
            sleep 2
            attempt=$((attempt + 1))
        done
    done
}

# Function to import dashboards
import_dashboards() {
    print_status "Importing Grafana dashboards..."
    
    # Create dashboards directory
    mkdir -p "$OBSERVABILITY_DIR/grafana/dashboards"
    
    # Copy existing dashboards if they exist
    if [ -d "$PROJECT_ROOT/dashboards" ]; then
        cp -r "$PROJECT_ROOT/dashboards"/* "$OBSERVABILITY_DIR/grafana/dashboards/" 2>/dev/null || true
        print_success "Existing dashboards copied"
    fi
    
    # Create a simple default dashboard
    cat > "$OBSERVABILITY_DIR/grafana/dashboards/default-dashboard.json" << 'EOF'
{
  "dashboard": {
    "title": "Application Overview",
    "panels": [
      {
        "title": "HTTP Request Rate",
        "type": "graph",
        "targets": [
          {
            "expr": "rate(http_requests_total[5m])",
            "legendFormat": "{{method}} {{route}}"
          }
        ]
      },
      {
        "title": "Response Time",
        "type": "graph",
        "targets": [
          {
            "expr": "histogram_quantile(0.95, rate(http_request_duration_seconds_bucket[5m]))",
            "legendFormat": "95th percentile"
          }
        ]
      }
    ]
  }
}
EOF
    
    print_success "Default dashboard created"
}

# Function to display final information
display_final_info() {
    print_success "Observability setup completed successfully!"
    echo
    echo "🌐 Access your observability tools:"
    echo "   - Grafana: http://localhost:$GRAFANA_PORT (admin/$ADMIN_PASSWORD)"
    echo "   - Prometheus: http://localhost:$PROMETHEUS_PORT"
    echo "   - Jaeger: http://localhost:$JAEGER_PORT"
    echo "   - Loki: http://localhost:$LOKI_PORT"
    echo
    echo "📊 Next steps:"
    echo "   1. Start your application: cd backend && npm start"
    echo "   2. Generate some traffic to see metrics"
    echo "   3. Check Grafana dashboards for visualizations"
    echo "   4. View traces in Jaeger"
    echo "   5. Query logs in Loki"
    echo
    echo "🔧 Management commands:"
    echo "   - Stop stack: docker-compose -f docker-compose.observability.yml down"
    echo "   - View logs: docker-compose -f docker-compose.observability.yml logs -f"
    echo "   - Restart: docker-compose -f docker-compose.observability.yml restart"
}

# Main function
main() {
    echo "🚀 Starting Observability Automation Setup..."
    echo "=============================================="
    
    # Parse command line arguments
    while [[ $# -gt 0 ]]; do
        case $1 in
            --environment)
                ENVIRONMENT="$2"
                shift 2
                ;;
            --service-name)
                SERVICE_NAME="$2"
                shift 2
                ;;
            --admin-password)
                ADMIN_PASSWORD="$2"
                shift 2
                ;;
            --help)
                echo "Usage: $0 [OPTIONS]"
                echo "Options:"
                echo "  --environment ENV     Set environment (development, staging, production)"
                echo "  --service-name NAME   Set service name"
                echo "  --admin-password PASS Set Grafana admin password"
                echo "  --help               Show this help message"
                exit 0
                ;;
            *)
                print_error "Unknown option: $1"
                exit 1
                ;;
        esac
    done
    
    # Execute setup steps
    check_prerequisites
    
    local project_type=$(detect_project_type)
    local database=$(detect_database)
    local ports=$(detect_ports)
    local backend_port=$(echo "$ports" | cut -d':' -f1)
    local frontend_port=$(echo "$ports" | cut -d':' -f2)
    
    install_dependencies "$project_type"
    generate_docker_compose "$backend_port" "$frontend_port"
    generate_prometheus_config "$backend_port" "$frontend_port"
    generate_grafana_datasources
    generate_loki_config
    generate_promtail_config
    setup_instrumentation "$project_type" "$database"
    deploy_observability_stack
    wait_for_services
    import_dashboards
    display_final_info
}

# Run main function
main "$@"
