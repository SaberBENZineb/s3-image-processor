variable "project_name" {
  description = "Project Name"
  type        = string
}

variable "bucket_name" {
  description = "S3 Bucket Name"
  type        = string
}

variable "secret_key" {
  description = "secret key"
  type        = string
  sensitive   = true
}

variable "access_key" {
  description = "access key"
  type        = string
  sensitive   = true
}

variable "region" {
  description = "AWS region"
  type        = string
}