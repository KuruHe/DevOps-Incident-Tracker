output "db_secret_name" {
  value = kubernetes_secret.db.metadata[0].name
}
