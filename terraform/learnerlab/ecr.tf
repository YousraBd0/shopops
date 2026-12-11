locals {
  services = ["ui", "catalog", "cart", "orders", "checkout"]
}

resource "aws_ecr_repository" "svc" {
  for_each     = toset(local.services)
  name         = "retail-${each.key}"
  force_delete = true # permet terraform destroy même avec des images
}