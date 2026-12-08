output "cluster_name" {
  description = "The cluster's name."
  value       = aws_ecs_cluster.this.name
}

output "service_names" {
  description = "The services' names, keyed like var.services."
  value       = { for k, s in aws_ecs_service.this : k => s.name }
}

output "family" {
  description = "The task definition family the deploy tool registers revisions of."
  value       = aws_ecs_task_definition.this.family
}

output "execution_role_arn" {
  description = "The task execution role, for task definitions the deploy tool registers."
  value       = aws_iam_role.execution.arn
}

output "security_group_id" {
  description = "The tasks' security group, to allow traffic in from a load balancer."
  value       = aws_security_group.tasks.id
}

output "log_group_name" {
  description = "The tasks' CloudWatch log group."
  value       = aws_cloudwatch_log_group.this.name
}
