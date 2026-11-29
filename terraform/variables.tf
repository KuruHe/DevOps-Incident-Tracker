variable "cluster_name" {
  description = "Name of the kind cluster."
  type        = string
  default     = "pulse"
}

variable "worker_nodes" {
  description = "Worker nodes besides the control plane. 0 keeps memory use low."
  type        = number
  default     = 0
}

variable "kubeconfig_path" {
  description = "Where the cluster's kubeconfig is written."
  type        = string
  default     = "~/.kube/pulse-kind.yaml"
}

variable "git_repo_url" {
  description = "Git repository ArgoCD watches."
  type        = string
  default     = "https://github.com/mengyokyu/DevOps-Incident-Tracker.git"
}

variable "git_revision" {
  description = "Branch ArgoCD tracks. CD force-updates the deploy branch with the new image tag after each green build on main."
  type        = string
  default     = "deploy"
}

variable "app_path" {
  description = "Kustomize path ArgoCD deploys (k8s/overlays/prod uses GHCR images, k8s/overlays/local uses images loaded into kind)."
  type        = string
  default     = "k8s/overlays/prod"
}
