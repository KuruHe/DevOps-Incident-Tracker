module "cluster" {
  source          = "./modules/kind-cluster"
  cluster_name    = var.cluster_name
  worker_nodes    = var.worker_nodes
  kubeconfig_path = var.kubeconfig_path
}

# The Kubernetes and Helm providers connect to the cluster created above.
provider "kubernetes" {
  host                   = module.cluster.endpoint
  client_certificate     = module.cluster.client_certificate
  client_key             = module.cluster.client_key
  cluster_ca_certificate = module.cluster.cluster_ca_certificate
}

provider "helm" {
  kubernetes {
    host                   = module.cluster.endpoint
    client_certificate     = module.cluster.client_certificate
    client_key             = module.cluster.client_key
    cluster_ca_certificate = module.cluster.cluster_ca_certificate
  }
}

module "platform" {
  source       = "./modules/platform"
  git_repo_url = var.git_repo_url
  git_revision = var.git_revision
  app_path     = var.app_path
}
