# CARTA on ilifu: My Kubernetes Infrastructure for Research

This repo contains the infrastructure code built to deploy CARTA (CARTA Astronomical Radio Telescope Array) on ilifu OpenStack using k3s. This setup serves as a baseline for research on Kubernetes ingress performance and load balancing for scientific visualization workloads.

## What This Builds

CARTA is a web-based viewer for astronomical data (FITS, HDF5, CASA files). This infrastructure provides a reproducible way to deploy the full stack on Kubernetes for testing different configurations and measuring performance. The setup includes:

- CARTA controller that manages user sessions and launches backend pods
- Individual backend pods per user (C++ visualization engine)
- OpenLDAP for authentication
- MongoDB for application state
- Traefik ingress for external access

## How It Works

Here's the basic flow implemented:

```
Browser → Traefik Ingress → CARTA Controller → Backend Pods (1 per user)
                              ↓
                        OpenLDAP + MongoDB
```

The controller creates a new backend pod every time someone logs in, and each pod gets access to a shared 30GB volume where test datasets are stored.

## What You Need to Run This

- `kubectl` pointing to an ilifu k3s cluster
- SSH access to the VM (uses bastion host)
- OpenStack dashboard access for volume management
- A VM with k3s running and a 30GB volume mounted at `/data/carta-shared`

## Deployment Steps

The manifests are organized into layers to make deployment easier:

### Option 1: Manual Deployment
#### 1. Foundation (LDAP + MongoDB)
```bash
kubectl apply -f k8s-manifests/carta-foundation/01-namespace.yaml
kubectl apply -f k8s-manifests/carta-foundation/02-ldap-manifests.yaml
kubectl apply -f k8s-manifests/carta-foundation/03-mongodb-manifests.yaml
```

#### 2. CARTA Application
```bash
kubectl apply -f k8s-manifests/carta-app/01-namespace.yaml
kubectl apply -f k8s-manifests/carta-app/02-storage-pvcs.yaml
kubectl apply -f k8s-manifests/carta-app/04-rbac.yaml
kubectl apply -f k8s-manifests/carta-app/05-mongodb-stack.yaml
kubectl apply -f k8s-manifests/carta-app/06-carta-controller-stack.yaml
kubectl apply -f k8s-manifests/carta-app/07-carta-ingress.yaml
```

### Option 2: Automated Deployment Scripts
```bash
# Deploy foundation layer
cd k8s-manifests/scripts
./deploy-carta-foundation.sh

# Deploy application layer
./deploy-carta-app.sh
```

## Accessing CARTA

### Production (via Ingress)
```bash
echo "154.114.10.189 carta.local" | sudo tee -a /etc/hosts
# Then visit http://carta.local
```

### Development (port-forwarding)
```bash
kubectl -n carta-app port-forward svc/carta-controller-service 3003:3003 3001:3001
echo "127.0.0.1 carta.local" | sudo tee -a /etc/hosts
# Then visit http://carta.local/dashboard
```

Port 3003 is HTTP, 3001 is WebSocket for real-time updates.

## Why These Choices Were Made

### k3s vs Kubespray
k3s was chosen because it's simpler and faster to deploy. For a single-node research cluster, the complexity of Kubespray isn't necessary. k3s also comes with Traefik built-in, which saves time.

### Shared Data Setup
A 30GB OpenStack volume is attached to the VM and mounted at `/data/carta-shared`. A hostPath PV is created that points to this mount. All backend pods mount the same PVC, so they can all access the test datasets stored there.

### Controller Security
The controller needs `privileged: true` because it creates and manages backend pods via the Kubernetes API. It's given a ServiceAccount with cluster-wide permissions for pod/service/PVC management. This enables it to create isolated environments per user.

## Testing Setup

The ICD-RxJS test suite is used to generate load and measure performance. It connects to the CARTA endpoint to test different scenarios and measure how the system behaves under various conditions.

## Research Goals

This baseline deployment enables investigation of:
- How different ingress configurations affect performance
- Load balancing strategies for scientific visualization workloads
- Auto-scaling policies based on visualization complexity
- Performance characteristics of the CARTA stack on Kubernetes

## Troubleshooting

### Common Issues Encountered
1. **Backend pods not starting**: Usually a PVC binding issue
2. **Authentication failures**: Check if LDAP is running
3. **Files not visible**: Make sure the shared volume is mounted and has data
4. **Ingress not accessible**: Check security groups and if Traefik is running

### Useful Commands
```bash
# Check what's running
kubectl -n carta-app get pods

# See controller logs
kubectl -n carta-app logs -l app=carta-controller

# Check if volumes are mounted
kubectl -n carta-app exec -it <backend-pod> -- ls -la /data
```

## Next Steps

Planned improvements include:
- Testing different ingress controllers
- Experimenting with load balancing strategies

This infrastructure provides a solid foundation for running experiments and measuring the impact of different configurations on CARTA performance.
