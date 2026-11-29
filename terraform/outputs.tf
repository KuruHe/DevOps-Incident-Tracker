output "cluster_name" {
  description = "Name of the kind cluster."
  value       = module.cluster.cluster_name
}

output "kubeconfig_path" {
  description = "Use with: export KUBECONFIG=<this path>"
  value       = module.cluster.kubeconfig_path
}

output "argocd_port_forward" {
  description = "Command to reach the ArgoCD UI at https://localhost:8443"
  value       = "kubectl -n argocd port-forward svc/argocd-server 8443:443"
}

output "argocd_admin_password_command" {
  description = "Command that prints the initial ArgoCD admin password."
  value       = "kubectl -n argocd get secret argocd-initial-admin-secret -o jsonpath='{.data.password}' | base64 -d"
}
