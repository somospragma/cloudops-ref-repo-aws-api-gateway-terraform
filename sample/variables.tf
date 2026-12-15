############################################################################
# Variables del Ejemplo (PC-IAC-002)
############################################################################
variable "client" {
  description = "Nombre del cliente"
  type        = string
}

variable "project" {
  description = "Nombre del proyecto"
  type        = string
}

variable "environment" {
  description = "Ambiente de despliegue"
  type        = string
}

variable "region" {
  description = "Región de AWS"
  type        = string
  default     = "us-east-1"
}

variable "account_id" {
  description = "Cuenta donde se aplica. El provider rechaza credenciales de otra cuenta."
  type        = string
}

variable "profile" {
  description = "Profile de AWS CLI para prueba local. Vacío en pipeline."
  type        = string
  default     = ""
}

variable "deploy_role_arn" {
  description = "Rol de despliegue que asume el pipeline. Vacío = no se asume rol."
  type        = string
  default     = ""
}

variable "common_tags" {
  description = "Etiquetas transversales de todo despliegue, aplicadas por default_tags del provider."
  type        = map(string)

  validation {
    condition = alltrue([
      for k in ["client", "project", "environment", "owner", "territory", "country", "cost-center", "aws-apn-id", "service"] :
      trimspace(lookup(var.common_tags, k, "")) != ""
    ])
    error_message = "common_tags debe traer, con valor: client, project, environment, owner, territory, country, cost-center, aws-apn-id y service."
  }
  validation {
    condition     = lookup(var.common_tags, "owner", "") == "people-dev" && lookup(var.common_tags, "aws-apn-id", "") == "cmjwdb4o8y3a47h4bkkgflol7"
    error_message = "owner y aws-apn-id son fijos: owner = \"people-dev\" y aws-apn-id = \"cmjwdb4o8y3a47h4bkkgflol7\"."
  }
}

############################################################################
# Backend privado (lo entrega otra IaC: networking y la del servicio)
############################################################################
variable "vpc_id" {
  description = "VPC del ALB privado."
  type        = string
}

variable "vpc_link_subnet_ids" {
  description = "Subredes privadas donde API Gateway crea las interfaces de red del VPC link V2."
  type        = list(string)
}

variable "alb_arn" {
  description = "ARN del ALB interno que recibe el tráfico."
  type        = string
}

variable "alb_cidr_blocks" {
  description = "CIDR de las subredes del ALB: hacia dónde sale el security group del VPC link."
  type        = list(string)
}

variable "backend_url" {
  description = "URL base del backend: define el header Host y el path que recibe el ALB (ej. http://api.interno.ejemplo.com)."
  type        = string
}
