# TaskFlow GitOps

GitOps configuration repository for **TaskFlow**. This repo is the single source of truth for the desired state of the application on Kubernetes. [Argo CD](https://argo-cd.readthedocs.io/) continuously syncs the cluster to what is committed here.

Application source code lives in a separate repository: [taskflow-application](https://github.com/Chitharanjank/taskflow-application).

## Architecture



**Flow**

1. A commit to the application repo triggers the GitHub Actions CI pipeline.
2. CI builds and pushes a new Docker image tagged with the commit SHA.
3. CI updates the image tag in this repo (or opens a PR).
4. Argo CD detects the change and syncs the cluster to match.
5. To roll back, revert the commit in this repo and Argo CD restores the previous version.

## Repository Structure

> Adjust to match your actual layout.

```
taskflow-gitops/
├── apps/                  # Argo CD Application manifests
│   └── taskflow.yaml
├── charts/ or base/       # Helm chart / Kustomize base for TaskFlow
│   ├── deployment.yaml
│   ├── service.yaml
│   └── ingress.yaml
├── environments/          # Per-environment values / overlays
│   ├── dev/
│   └── prod/
└── README.md
```

## Tech Stack

| Area | Tools |
|------|-------|
| Container platform | Kubernetes ([Amazon EKS / minikube / kind]) |
| GitOps / CD | Argo CD |
| Packaging | [Helm / Kustomize] |
| CI | GitHub Actions |
| Containers | Docker, [Docker Hub / Amazon ECR] |

## Prerequisites

- A running Kubernetes cluster and `kubectl` access
- Argo CD installed in the cluster
- `helm` (if using Helm)
- Access to the container registry used by the application

## Getting Started

**1. Install Argo CD** (if not already installed)

```bash
kubectl create namespace argocd
kubectl apply -n argocd -f https://raw.githubusercontent.com/argoproj/argo-cd/stable/manifests/install.yaml
```

**2. Register the application**

```bash
kubectl apply -f apps/taskflow.yaml
```

**3. Access the Argo CD UI**

```bash
kubectl port-forward svc/argocd-server -n argocd 8080:443
# Initial admin password
kubectl -n argocd get secret argocd-initial-admin-secret -o jsonpath="{.data.password}" | base64 -d
```

Open https://localhost:8080 and confirm the `taskflow` application shows **Synced** and **Healthy**.

## Deploying a Change

1. Merge code into `taskflow-application`.
2. CI builds the image and updates the tag in this repo.
3. Argo CD syncs automatically (automated sync with self-heal and prune enabled).

To deploy manually, update the image tag in `[path/to/values.yaml]`, commit and push.

## Rollback

```bash
git revert <commit-sha>
git push origin main
```

Argo CD syncs the cluster back to the previous state.

## Related Repositories

- [taskflow-application](https://github.com/Chitharanjank/taskflow-application): application source code and CI pipeline

## Author

**Chitharanjan K**: [LinkedIn](https://www.linkedin.com/in/chitharanjank/) | [GitHub](https://github.com/Chitharanjank)
