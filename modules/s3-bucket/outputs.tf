output "bucket_id" {
  description = "Имя (ID) бакета"
  value       = aws_s3_bucket.this.id
}

output "bucket_arn" {
  description = "ARN бакета"
  value       = aws_s3_bucket.this.arn
}

output "bucket_domain_name" {
  description = "Доменное имя бакета"
  value       = aws_s3_bucket.this.bucket_domain_name
}
