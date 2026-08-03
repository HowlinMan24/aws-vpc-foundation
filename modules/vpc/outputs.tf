output "vpc_id" {
  value = aws_vpc.this.id
}

output "public_subnet_ids" {
  value = aws_subnet.public[*].id
}

output "private_subnet_ids" {
  value = aws_subnet.private[*].id
}

output "vpc_endpoints_security_group_id" {
  value = aws_security_group.vpc_endpoints.id
}

output "s3_prefix_list_id" {
  description = "Managed prefix list ID of the S3 gateway endpoint, used to scope egress rules to it since gateway endpoints have no security group"
  value       = aws_vpc_endpoint.s3.prefix_list_id
}
