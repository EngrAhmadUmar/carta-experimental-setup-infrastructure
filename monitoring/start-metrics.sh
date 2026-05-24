#!/bin/bash

# Start Infrastructure Metrics Collection
# This script starts Prometheus and Grafana port forwards for experiment monitoring

set -e

echo "=== STARTING CARTA EXPERIMENT METRICS COLLECTION ==="
echo ""

# Check if kubectl is available
if ! command -v kubectl &> /dev/null; then
    echo "❌ kubectl not found. Please ensure kubectl is installed and configured."
    exit 1
fi

# Check if monitoring namespace exists
if ! kubectl get namespace monitoring >/dev/null 2>&1; then
    echo "❌ Monitoring namespace not found. Please run ./monitoring/setup-monitoring.sh first."
    exit 1
fi

# Check if services are available
if ! kubectl get svc -n monitoring monitoring-kube-prometheus-prometheus >/dev/null 2>&1; then
    echo "❌ Prometheus service not found. Please check monitoring setup."
    exit 1
fi

if ! kubectl get svc -n monitoring monitoring-grafana >/dev/null 2>&1; then
    echo "❌ Grafana service not found. Please check monitoring setup."
    exit 1
fi

# Kill any existing port forwards
echo "🧹 Cleaning up existing port forwards..."
pkill -f "kubectl port-forward.*9090" 2>/dev/null || true
pkill -f "kubectl port-forward.*3000" 2>/dev/null || true
sleep 2

# Start Prometheus port forward
echo "📊 Starting Prometheus port forward..."
kubectl port-forward -n monitoring svc/monitoring-kube-prometheus-prometheus 9090:9090 &
PROMETHEUS_PID=$!

# Start Grafana port forward
echo "📈 Starting Grafana port forward..."
kubectl port-forward -n monitoring svc/monitoring-grafana 3000:80 &
GRAFANA_PID=$!

# Wait for port forwards to be ready
echo "⏳ Waiting for services to be ready..."
sleep 5

# Test Prometheus connection
if curl -s http://localhost:9090/api/v1/query?query=up >/dev/null 2>&1; then
    echo "✅ Prometheus is ready at http://localhost:9090"
else
    echo "❌ Prometheus connection failed"
    exit 1
fi

# Test Grafana connection
if curl -s http://localhost:3000/api/health >/dev/null 2>&1; then
    echo "✅ Grafana is ready at http://localhost:3000"
else
    echo "❌ Grafana connection failed"
    exit 1
fi

# Save PIDs for cleanup
echo $PROMETHEUS_PID > .prometheus.pid
echo $GRAFANA_PID > .grafana.pid

echo ""
echo "🎯 METRICS COLLECTION STARTED SUCCESSFULLY!"
echo ""
echo "📊 Access URLs:"
echo "   Prometheus: http://localhost:9090"
echo "   Grafana: http://localhost:3000 (admin/prom-operator)"
echo ""
echo "🔍 Key Metrics to Monitor:"
echo "   - Controller CPU: rate(container_cpu_usage_seconds_total{pod=~\"carta-controller-.*\"}[5m])"
echo "   - Controller Memory: container_memory_working_set_bytes{pod=~\"carta-controller-.*\"}"
echo "   - Backend Pod Count: count(kube_pod_info{pod=~\"carta-backend-.*\"})"
echo "   - Traefik Requests: rate(traefik_http_requests_total[5m])"
echo ""
echo "🛑 To stop metrics collection, run: ./monitoring/stop-metrics.sh"
echo ""

# Keep script running to maintain port forwards
echo "Press Ctrl+C to stop metrics collection..."
trap 'echo ""; echo "🛑 Stopping metrics collection..."; ./monitoring/stop-metrics.sh; exit' INT

# Wait for user to stop
wait

