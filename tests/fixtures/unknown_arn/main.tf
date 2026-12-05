# Root de prueba: el ARN del rol viene de un recurso creado en el mismo apply (desconocido en el plan).
terraform {
  required_providers {
    aws = {
      source = "hashicorp/aws"
    }
  }
}

resource "aws_iam_role" "shared" {
  name               = "shared-apigw-cloudwatch"
  assume_role_policy = jsonencode({ Version = "2012-10-17", Statement = [] })
}

module "api" {
  source    = "../../.."
  providers = { aws.project = aws }

  client      = "acme"
  project     = "demo"
  environment = "dev"
  region      = "us-east-1"

  api_config = {
    hub = {
      stage_name = "v1"
      routes     = { "/health" = { integration_type = "MOCK" } }
    }
  }

  api_gateway_account = {
    create_role         = false
    cloudwatch_role_arn = aws_iam_role.shared.arn
  }
}

output "rest_api_ids" {
  value = module.api.rest_api_ids
}
