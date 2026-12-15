############################################################################
# Configuración de Providers (PC-IAC-005)
############################################################################
provider "aws" {
  alias  = "principal"
  region = var.region

  # Prueba local: profile de AWS CLI. Vacío en pipeline (cadena de credenciales por defecto).
  profile = var.profile != "" ? var.profile : null

  # Pipeline: asume el rol de despliegue. Vacío = no se asume rol.
  dynamic "assume_role" {
    for_each = var.deploy_role_arn == "" ? [] : [1]
    content {
      role_arn = var.deploy_role_arn
    }
  }

  # Corta el plan si las credenciales son de otra cuenta.
  allowed_account_ids = [var.account_id]

  default_tags {
    tags = var.common_tags
  }
}

terraform {
  required_version = ">= 1.5.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 6.25.0"
    }
  }
}
