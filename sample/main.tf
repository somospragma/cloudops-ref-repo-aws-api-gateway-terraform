############################################################################
# Ejemplo: REST API con VPC link V2 hacia un ALB privado
############################################################################
module "api_gateway" {
  source = "../"
  providers = {
    aws.project = aws.principal
  }

  client      = var.client
  project     = var.project
  environment = var.environment
  region      = var.region

  api_config = {
    main = {
      description = "REST API con integración privada a un ALB por VPC link V2"
      stage_name  = "v1"

      # VPC link V2 de la API, con su security group (salida hacia el ALB)
      vpc_link_v2 = {
        create             = true
        subnet_ids         = var.vpc_link_subnet_ids
        vpc_id             = var.vpc_id
        egress_cidr_blocks = var.alb_cidr_blocks
        egress_ports       = [80]
      }

      routes = {
        # Health del API Gateway: respuesta fija, sin backend
        "/health" = {
          methods          = ["GET"]
          integration_type = "MOCK"
          mock_status_code = 200
          mock_response    = "{\"status\":\"ok\"}"
          api_key_required = true
          authorization    = "AWS_IAM"
        }
        # Todo /api/... va al ALB privado; el sub-path se reenvía tal cual (proxy passthrough)
        "/api/{proxy+}" = {
          methods            = ["ANY"]
          integration_type   = "VPC_LINK"
          integration_target = var.alb_arn
          backend_url        = "${var.backend_url}/api"
          http_method        = "ANY"
          api_key_required   = true
          authorization      = "AWS_IAM"
        }
      }

      api_keys = {
        consumidor = {
          description  = "Consumidor de ejemplo"
          rate_limit   = 50
          burst_limit  = 100
          quota_limit  = 100000
          quota_period = "MONTH"
        }
      }

      # Los logs de acceso del módulo crean el rol de CloudWatch de la CUENTA (aws_api_gateway_account),
      # único por cuenta y región. Se dejan apagados en el ejemplo.
      logs = { enabled = false }
    }
  }
}
