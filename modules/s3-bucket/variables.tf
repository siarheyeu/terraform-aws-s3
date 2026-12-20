variable "bucket_name" {
  description = "Имя S3-бакета (глобально уникальное)"
  type        = string

  validation {
    condition     = length(var.bucket_name) >= 3 && length(var.bucket_name) <= 63
    error_message = "Имя бакета должно быть от 3 до 63 символов."
  }
}

variable "environment" {
  description = "Окружение (dev, staging, prod)"
  type        = string

  validation {
    condition     = contains(["dev", "staging", "prod"], var.environment)
    error_message = "Допустимые значения: dev, staging, prod."
  }
}

variable "enable_versioning" {
  description = "Включить версионирование"
  type        = bool
  default     = true
}

variable "additional_tags" {
  description = "Дополнительные теги"
  type        = map(string)
  default     = {}
}
