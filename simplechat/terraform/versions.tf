# Fijar las versiones de Terraform y de los proveedores con los que gestiona recursos de la nube.
# Las versiones elegidas de los proveedores se registran en .terraform.lock.hcl y se comparten mediante Git.
terraform {
  required_version = ">= 1.10.0, < 2.0.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.73"
    }
    archive = {
      source  = "hashicorp/archive"
      version = "~> 2.8"
    }
  }

  # El estado registra la relación entre la configuración y los recursos reales y se guarda
  # en un bucket S3 de tu cuenta de AWS. Se conserva al borrar el Codespace.
  # Configura el bucket y los demás valores en backend.hcl y cárgalo así:
  #   terraform init -backend-config=backend.hcl
  # scripts/setup-state-bucket.sh crea backend.hcl.
  # use_lockfile = true usa un archivo de bloqueo en S3 para impedir operaciones simultáneas.
  backend "s3" {}
}
