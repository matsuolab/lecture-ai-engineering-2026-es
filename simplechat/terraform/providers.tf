provider "aws" {
  region = var.aws_region

  # Evitar que Terraform despliegue recursos en una cuenta equivocada.
  # Si terraform.tfvars indica el ID de tu cuenta de AWS, Terraform rechaza
  # plan y apply con credenciales de otra cuenta.
  allowed_account_ids = var.allowed_account_ids

  # Etiquetas de todos los recursos creados por este proveedor
  default_tags {
    tags = {
      Project     = var.project_name
      Environment = "Dev"
      ManagedBy   = "Terraform"
    }
  }
}

# Fuentes de datos de la cuenta y la región del despliegue
data "aws_caller_identity" "current" {}
data "aws_region" "current" {}
