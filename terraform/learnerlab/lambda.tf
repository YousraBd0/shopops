data "aws_caller_identity" "current" {}

# Archive S3 des rapports d'incident
# Bucket des rapports : cree avec la CLI (le Learner Lab bloque sa gestion par Terraform)
locals {
  reports_bucket = "shopops-incidents-${data.aws_caller_identity.current.account_id}"
}
# Topic SNS : recoit l'alarme CloudWatch
resource "aws_sns_topic" "alerts" {
  name = "shopops-alerts"
}

# Code de la Lambda (zippe automatiquement)
data "archive_file" "incident" {
  type        = "zip"
  source_file = "${path.module}/incident.py"
  output_path = "${path.module}/incident.zip"
}

resource "aws_lambda_function" "incident" {
  function_name    = "shopops-incident-handler"
  role             = data.aws_iam_role.lab_role.arn
  runtime          = "python3.12"
  handler          = "incident.handler"
  filename         = data.archive_file.incident.output_path
  source_code_hash = data.archive_file.incident.output_base64sha256
  timeout          = 15

  environment {
    variables = {
      TABLE_NAME = aws_dynamodb_table.incidents.name
      BUCKET     = local.reports_bucket
    }
  }
}

resource "aws_sns_topic_subscription" "lambda" {
  topic_arn = aws_sns_topic.alerts.arn
  protocol  = "lambda"
  endpoint  = aws_lambda_function.incident.arn
}

resource "aws_lambda_permission" "sns" {
  statement_id  = "AllowSNSInvoke"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.incident.function_name
  principal     = "sns.amazonaws.com"
  source_arn    = aws_sns_topic.alerts.arn
}

# Alarme : CPU moyen des noeuds EKS > 75 %
resource "aws_cloudwatch_metric_alarm" "cpu_high" {
  alarm_name          = "shopops-eks-cpu-high"
  namespace           = "AWS/EC2"
  metric_name         = "CPUUtilization"
  statistic           = "Average"
  period              = 300
  evaluation_periods  = 1
  threshold           = 75
  comparison_operator = "GreaterThanThreshold"
  treat_missing_data  = "notBreaching"

  dimensions = {
    AutoScalingGroupName = aws_eks_node_group.workers.resources[0].autoscaling_groups[0].name
  }

  alarm_actions = [aws_sns_topic.alerts.arn]
}