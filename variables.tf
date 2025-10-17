variable "aws_region" {
  description = "AWS region for resource deployment"
  type        = string
}

variable "project_name" {
  description = "Project name for resource naming and tagging"
  type        = string
}

variable "ami_id" {
  description = "Amazon Machine Image ID for EC2 instances"
  type        = string
}

variable "instance_type" {
  description = "EC2 instance type"
  type        = string
}

variable "ssh_key_name" {
  description = "Name of the SSH key pair for EC2 access"
  type        = string
}

variable "vpc_name" {
  description = "Name of the existing VPC"
  type        = string
}

variable "ec2_security_group_name" {
  description = "Name of the existing EC2 security group"
  type        = string
}

variable "http_security_group_name" {
  description = "Name of the existing HTTP security group"
  type        = string
}

variable "lb_security_group_name" {
  description = "Name of the existing load balancer security group"
  type        = string
}

variable "instance_profile_name" {
  description = "Name of the existing IAM instance profile"
  type        = string
}

variable "public_subnet_cidr_a" {
  description = "CIDR block for public subnet A"
  type        = string
}

variable "private_subnet_cidr_a" {
  description = "CIDR block for private subnet A"
  type        = string
}

variable "public_subnet_cidr_b" {
  description = "CIDR block for public subnet B"
  type        = string
}

variable "private_subnet_cidr_b" {
  description = "CIDR block for private subnet B"
  type        = string
}