variable "vpc_id" {
  description = "VPC ID the instance and its security group belong to"
  type        = string
}

variable "private_subnet_id" {
  description = "Private subnet ID to launch the instance into"
  type        = string
}

variable "vpc_endpoints_security_group_id" {
  description = "Security group ID of the VPC interface endpoints, so the instance SG can allow egress to it"
  type        = string
}

variable "s3_prefix_list_id" {
  description = "Prefix list ID of the S3 gateway endpoint, so the instance SG can allow egress to it (gateway endpoints have no security group of their own)"
  type        = string
}

variable "instance_type" {
  description = "EC2 instance type"
  type        = string
  default     = "t3.micro"
}

variable "name_prefix" {
  description = "Prefix applied to all resource Name tags"
  type        = string
}

variable "tags" {
  description = "Common tags applied to all resources"
  type        = map(string)
  default     = {}
}
