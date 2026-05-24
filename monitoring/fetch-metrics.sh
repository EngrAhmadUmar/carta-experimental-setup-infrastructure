#!/bin/bash

# Fetch Infrastructure Metrics Data
# This script collects metrics data from Prometheus for analysis

set -e

EXPERIMENT_NAME=${1:-"experiment-$(date +%Y%m%d-%H%M%S)"}
OUTPUT_DIR="experiment-data/$EXPERIMENT_NAME"

echo "=== FETCHING CARTA EXPERIMENT METRICS ==="
echo "Experiment: $EXPERIMENT_NAME"
echo "Output Directory: $OUTPUT_DIR"
echo ""

# Create output directory
mkdir -p "$OUTPUT_DIR"

# Check if Prometheus is accessible
if ! curl -s http://localhost:9090/api/v1/query?query=up >/dev/null 2>&1; then
    echo "❌ Prometheus not accessible. Please start metrics collection first:"
    echo "   ./monitoring/start-metrics.sh"
    exit 1
fi

echo "📊 Fetching metrics from Prometheus..."

# Function to query Prometheus and save to file
query_and_save() {
    local query="$1"
    local filename="$2"
    local description="$3"
    
    echo "   Fetching $description..."
    local response=$(curl -s "http://localhost:9090/api/v1/query?query=${query}" 2>/dev/null)
    
    if echo "$response" | grep -q '"status":"success"'; then
        echo "$response" > "$OUTPUT_DIR/$filename"
        echo "   ✅ $description saved to $filename"
    else
        echo "   ⚠️  Failed to fetch $description"
        echo "   Response: $response"
    fi
}

# Fetch controller metrics
query_and_save "rate(container_cpu_usage_seconds_total{pod=~\"carta-controller-.*\"}[5m])" "controller-cpu.json" "Controller CPU usage"
query_and_save "container_memory_working_set_bytes{pod=~\"carta-controller-.*\"}" "controller-memory.json" "Controller memory usage"
query_and_save "rate(container_cpu_usage_seconds_total{pod=~\"carta-controller-.*\"}[5m])" "controller-cpu-rate.json" "Controller CPU rate"

# Fetch backend metrics
query_and_save "count(kube_pod_info{pod=~\"carta-backend-.*\"})" "backend-count.json" "Backend pod count"
query_and_save "rate(container_cpu_usage_seconds_total{pod=~\"carta-backend-.*\"}[5m])" "backend-cpu.json" "Backend CPU usage"
query_and_save "container_memory_working_set_bytes{pod=~\"carta-backend-.*\"}" "backend-memory.json" "Backend memory usage"

# Fetch Traefik metrics
query_and_save "rate(traefik_http_requests_total[5m])" "traefik-requests.json" "Traefik request rate"
query_and_save "traefik_http_requests_total" "traefik-requests-total.json" "Traefik total requests"
query_and_save "rate(traefik_http_request_duration_seconds_bucket[5m])" "traefik-duration.json" "Traefik request duration"

# Fetch load balancing metrics
query_and_save "rate(traefik_http_requests_total{service=\"carta-controller-service\"}[5m])" "traefik-service-requests.json" "Traefik service requests"
query_and_save "sum(rate(traefik_http_requests_total{service=\"carta-controller-service\"}[5m])) by (backend)" "traefik-load-distribution.json" "Traefik load distribution"

# Fetch network metrics
query_and_save "rate(container_network_receive_bytes_total{pod=~\"carta-controller-.*\"}[5m])" "controller-network-rx.json" "Controller network receive"
query_and_save "rate(container_network_transmit_bytes_total{pod=~\"carta-controller-.*\"}[5m])" "controller-network-tx.json" "Controller network transmit"

# Fetch system metrics
query_and_save "kube_pod_info{pod=~\"carta-controller-.*\"}" "controller-pod-info.json" "Controller pod information"
query_and_save "kube_pod_info{pod=~\"carta-backend-.*\"}" "backend-pod-info.json" "Backend pod information"

# Create experiment metadata
cat > "$OUTPUT_DIR/experiment-metadata.json" << EOF
{
  "experiment_name": "$EXPERIMENT_NAME",
  "timestamp": "$(date -u +%Y-%m-%dT%H:%M:%SZ)",
  "infrastructure": {
    "ingress_controller": "traefik",
    "controller_replicas": 3,
    "backend_scaling": "dynamic",
    "sticky_sessions": "enabled"
  },
  "metrics_collected": [
    "controller-cpu.json",
    "controller-memory.json",
    "backend-count.json",
    "backend-cpu.json",
    "backend-memory.json",
    "traefik-requests.json",
    "traefik-duration.json",
    "traefik-load-distribution.json",
    "controller-network-rx.json",
    "controller-network-tx.json"
  ],
  "prometheus_queries": {
    "controller_cpu": "rate(container_cpu_usage_seconds_total{pod=~\"carta-controller-.*\"}[5m])",
    "controller_memory": "container_memory_working_set_bytes{pod=~\"carta-controller-.*\"}",
    "backend_count": "count(kube_pod_info{pod=~\"carta-backend-.*\"})",
    "traefik_requests": "rate(traefik_http_requests_total[5m])",
    "traefik_load_distribution": "sum(rate(traefik_http_requests_total{service=\"carta-controller-service\"}[5m])) by (backend)"
  }
}
EOF

echo ""
echo "✅ METRICS COLLECTION COMPLETE!"
echo ""
echo "📁 Data saved to: $OUTPUT_DIR"
echo ""
echo "📊 Files created:"
ls -la "$OUTPUT_DIR"
echo ""
echo "🔍 To analyze the data:"
echo "   - View raw JSON files in $OUTPUT_DIR"
echo "   - Use experiment-metadata.json for context"
echo "   - Correlate with your application metrics"
echo ""
echo "📈 Next steps:"
echo "   1. Run your experiment"
echo "   2. Collect application metrics"
echo "   3. Correlate infrastructure and application data"
echo "   4. Analyze load balancing effectiveness"

