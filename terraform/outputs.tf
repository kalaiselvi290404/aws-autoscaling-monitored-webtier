output "alb_dns_name" {
  description = "Public DNS name of the ALB"
  value       = aws_lb.main.dns_name
}

output "asg_name" {
  description = "Name of the Auto Scaling Group"
  value       = aws_autoscaling_group.web.name
}

output "vpc_id" {
  description = "ID of the VPC"
  value       = aws_vpc.main.id
}

output "web_security_group_id" {
  description = "Security group ID attached to web tier instances"
  value       = aws_security_group.web_sg.id
}

output "ssm_transfer_bucket" {
  description = "S3 bucket used by the aws_ssm Ansible connection plugin for file transfer"
  value       = aws_s3_bucket.ssm_transfer.bucket
}
