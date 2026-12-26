output "security_group_ids" {
  description = "alb / app / db => SG ID"
  value       = { for k, sg in aws_security_group.this : k => sg.id }
}
