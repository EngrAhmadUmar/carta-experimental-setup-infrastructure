#!/bin/bash

# Stop Infrastructure Metrics Collection
# This script stops Prometheus and Grafana port forwards

echo "=== STOPPING CARTA EXPERIMENT METRICS COLLECTION ==="
echo ""

# Kill Prometheus port forward
if [ -f .prometheus.pid ]; then
    PROMETHEUS_PID=$(cat .prometheus.pid)
    if kill $PROMETHEUS_PID 2>/dev/null; then
        echo "✅ Prometheus port forward stopped (PID: $PROMETHEUS_PID)"
    else
        echo "⚠️  Prometheus port forward was not running"
    fi
    rm .prometheus.pid
else
    echo "⚠️  No Prometheus PID file found"
fi

# Kill Grafana port forward
if [ -f .grafana.pid ]; then
    GRAFANA_PID=$(cat .grafana.pid)
    if kill $GRAFANA_PID 2>/dev/null; then
        echo "✅ Grafana port forward stopped (PID: $GRAFANA_PID)"
    else
        echo "⚠️  Grafana port forward was not running"
    fi
    rm .grafana.pid
else
    echo "⚠️  No Grafana PID file found"
fi

# Kill any remaining port forwards
echo "🧹 Cleaning up any remaining port forwards..."
pkill -f "kubectl port-forward.*9090" 2>/dev/null || true
pkill -f "kubectl port-forward.*3000" 2>/dev/null || true

echo ""
echo "🛑 METRICS COLLECTION STOPPED"
echo ""
echo "📊 To restart metrics collection, run: ./monitoring/start-metrics.sh"
echo "📈 To fetch collected metrics, run: ./monitoring/fetch-metrics.sh [experiment-name]"

