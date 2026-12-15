############################################################################
# Requisitos de Versión de Terraform y Providers (PC-IAC-006)
############################################################################

terraform {
  required_version = ">= 1.5.0"

  required_providers {
    aws = {
      source                = "hashicorp/aws"
      version               = ">= 6.25.0"   # integration_target (VPC link V2 en REST APIs) existe desde 6.25.0
      configuration_aliases = [aws.project] # Alias Consumidor Obligatorio (PC-IAC-005)
    }
  }
}
