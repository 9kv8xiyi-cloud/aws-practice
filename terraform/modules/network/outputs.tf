output "vpc_id" {
  description = "VPC ID"
  value       = aws_vpc.this.id
}

output "subnet_ids" {
  description = "サブネット名 => サブネット ID"
  value       = { for k, s in aws_subnet.this : k => s.id }
}

output "nat_public_ips" {
  description = "決済代行へ登録する固定グローバル IP"
  value       = { for k, e in aws_eip.nat : k => e.public_ip }
}
