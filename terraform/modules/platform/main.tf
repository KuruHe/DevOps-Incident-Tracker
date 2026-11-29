terraform {
  required_providers {
    helm       = { source = "hashicorp/helm" }
    kubernetes = { source = "hashicorp/kubernetes" }
    random     = { source = "hashicorp/random" }
  }
}

# --- Application namespace and database secret -------------------------------
# The password is generated here and lives only in Terraform state and the cluster,
# never in Git. The manifests in k8s/ reference the Secret by name.
resource "kubernetes_namespace" "pulse" {
  metadata {
    name = "pulse"
  }
}

resource "random_password" "db" {
  length  = 24
  special = false
}

resource "kubernetes_secret" "db" {
  metadata {
    name      = "pulse-db"
    namespace = kubernetes_namespace.pulse.metadata[0].name
  }
  data = {
    POSTGRES_PASSWORD = random_password.db.result
  }
}

# --- GitOps: ArgoCD ------------------------------------------------------------
resource "helm_release" "argocd" {
  name             = "argocd"
  namespace        = "argocd"
  create_namespace = true
  repository       = "https://argoproj.github.io/argo-helm"
  chart            = "argo-cd"
  wait             = true
  timeout          = 600

  # Trimmed down to save memory on a laptop.
  values = [yamlencode({
    dex            = { enabled = false }
    notifications  = { enabled = false }
    applicationSet = { enabled = false }
    redis          = { resources = { limits = { memory = "128Mi" } } }
    server         = { resources = { limits = { memory = "256Mi" } } }
    controller     = { resources = { limits = { memory = "512Mi" } } }
    repoServer     = { resources = { limits = { memory = "256Mi" } } }
  })]
}

# The Application that makes ArgoCD deploy the app from Git and keep it in sync.
resource "helm_release" "pulse_app" {
  name       = "pulse-app"
  namespace  = "argocd"
  repository = "https://argoproj.github.io/argo-helm"
  chart      = "argocd-apps"
  depends_on = [helm_release.argocd, kubernetes_secret.db]

  values = [yamlencode({
    # Role-based access control for GitOps: the pulse project may only deploy this repository
    # into the pulse namespace, and may only create Namespace-level cluster resources.
    projects = {
      pulse = {
        namespace                = "argocd"
        description              = "Pulse Incident Tracker"
        sourceRepos              = [var.git_repo_url]
        destinations             = [{ server = "https://kubernetes.default.svc", namespace = "pulse" }]
        clusterResourceWhitelist = [{ group = "", kind = "Namespace" }]
      }
    }
    applications = {
      pulse = {
        namespace = "argocd"
        project   = "pulse"
        source = {
          repoURL        = var.git_repo_url
          targetRevision = var.git_revision
          path           = var.app_path
        }
        destination = {
          server    = "https://kubernetes.default.svc"
          namespace = "pulse"
        }
        syncPolicy = {
          automated   = { prune = true, selfHeal = true }
          syncOptions = ["ServerSideApply=true"]
        }
      }
    }
  })]
}
