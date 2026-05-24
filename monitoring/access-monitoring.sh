#!/bin/bash

echo "=== CARTA EXPERIMENT MONITORING ACCESS ==="
echo ""

# Get pod names
PROMETHEUS_POD=$(kubectl get pods -n monitoring | grep prometheus | grep Running | awk '{print $1}' | head -1)
GRAFANA_POD=$(kubectl get pods -n monitoring | grep grafana | grep Running | awk '{print $1}' | head -1)

echo "📊 PROMETHEUS ACCESS:"
echo "   kubectl port-forward -n monitoring svc/monitoring-kube-prometheus-prometheus 9090:9090"
echo "   Then open: http://localhost:9090"
echo ""

echo "📈 GRAFANA ACCESS:"
echo "   kubectl port-forward -n monitoring svc/monitoring-grafana 3000:80"
echo "   Then open: http://localhost:3000"
echo "   Username: admin"
echo "   Password: prom-operator"
echo ""

echo "🔍 KEY METRICS TO MONITOR:"
echo "   - Controller CPU: rate(container_cpu_usage_seconds_total{pod=~\"carta-controller-.*\"}[5m])"
echo "   - Controller Memory: container_memory_working_set_bytes{pod=~\"carta-controller-.*\"}"
echo "   - Backend Pod Count: count(kube_pod_info{pod=~\"carta-backend-.*\"})"
echo "   - Traefik Requests: rate(traefik_http_requests_total[5m])"
echo ""

echo "🚀 STARTING PORT FORWARDS..."
echo "Press Ctrl+C to stop"
echo ""

# Start port forwards in background
kubectl port-forward -n monitoring svc/monitoring-kube-prometheus-prometheus 9090:9090 &
PROMETHEUS_PID=$!

kubectl port-forward -n monitoring svc/monitoring-grafana 3000:80 &
GRAFANA_PID=$!

# Wait for user to stop
trap "kill $PROMETHEUS_PID $GRAFANA_PID; exit" INT
wait
