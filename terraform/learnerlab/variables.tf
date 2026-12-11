variable "cluster_version" {
  description = "Version Kubernetes du cluster EKS"
  type        = string
  default     = "1.33"
}

variable "my_ip_cidr" {
  description = "Adresse IP autorisée à accéder à Jenkins"
  type        = string
}