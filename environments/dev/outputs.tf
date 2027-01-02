output "bucket_arn" {
  description = "ARN созданного бакета"
  value       = module.s3_bucket.bucket_arn
}

output "bucket_id" {
  description = "Имя созданного бакета"
  value       = module.s3_bucket.bucket_id
}
