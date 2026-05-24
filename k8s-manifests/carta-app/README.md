# CARTA Application Manifests

Core Kubernetes resources for the CARTA stack on k3s/Kubernetes.

## Apply Order

| File | Resource |
|------|----------|
| `01-namespace.yaml` | Namespace `carta-app` |
| `02-storage-pvcs.yaml` | PersistentVolumeClaims |
| `04-rbac.yaml` | ServiceAccount, ClusterRole (pod management) |
| `05-mongodb-stack.yaml` | MongoDB StatefulSet |
| `06-carta-controller-stack.yaml` | CARTA controller Deployment (3 replicas) |
| `07-carta-ingress.yaml` | Traefik Ingress (default) |

```bash
cd ../scripts && ./deploy-carta-app.sh
```

For alternate ingress and scaling experiments, see [`../experiments/`](../experiments/).

Full documentation: [repository README](../../README.md).
