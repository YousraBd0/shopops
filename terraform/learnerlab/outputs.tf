output "vpc_id" {
  value = aws_vpc.main.id
}

output "subnet_ids" {
  value = aws_subnet.public[*].id
}

output "ecr_urls" {
  value = { for k, r in aws_ecr_repository.svc : k => r.repository_url }
}

output "configure_kubectl" {
  value = "aws eks update-kubeconfig --name ${aws_eks_cluster.shopops.name} --region us-east-1"
}

output "jenkins_url" {
  value = "http://${aws_instance.jenkins.public_ip}:8080"
}

output "sns_topic_arn" {
  value = aws_sns_topic.alerts.arn
}

output "reports_bucket" {
  value = local.reports_bucket
}
