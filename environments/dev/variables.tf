variable "aws_region" {
  description = "AWS регион"
  type        = string
  default     = "us-east-1"
}

variable "bucket_name" {
  description = "Имя создаваемого S3-бакета"
  type        = string
}
