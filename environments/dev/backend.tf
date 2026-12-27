terraform {
  backend "s3" {
    # Значения подставляются при init через -backend-config или переменные
    # bucket         = "..."   # имя бакета для state
    # key            = "dev/terraform.tfstate"
    # region         = "us-east-1"
    # dynamodb_table = "terraform-locks"
    # encrypt        = true
  }
}
