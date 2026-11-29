# Terraform

Creates the whole platform on your machine, reproducibly:

- `modules/kind-cluster` — a local Kubernetes cluster (kind). Variables: name, worker nodes, kubeconfig path.
- `modules/platform` — the `pulse` namespace, a generated database Secret, ArgoCD, and the ArgoCD
  Application that deploys `k8s/overlays/prod` from Git.

```sh
cd terraform
terraform init
terraform apply          # builds everything
export KUBECONFIG=$(terraform output -raw kubeconfig_path)
terraform destroy        # removes everything; apply again to rebuild the same platform
```

Requires Docker. State is local and ignored by Git. If `terraform init` times out downloading providers
(common when IPv6 is broken), run `TF_REGISTRY_CLIENT_TIMEOUT=120 terraform init`.

To test without published images, load local ones and point ArgoCD at the local overlay:
```sh
docker compose build
terraform apply -target=module.cluster
kind load docker-image pulse-backend:dev pulse-frontend:dev --name pulse
terraform apply -var app_path=k8s/overlays/local -var git_revision=<branch>
```
