variable "cluster_name" {
  type = string
}

variable "worker_nodes" {
  type    = number
  default = 0
}

variable "kubeconfig_path" {
  type = string
}
