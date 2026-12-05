# Funcionalidad nueva: api_gateway_account (no crear el ajuste de cuenta / rol existente).
# Sin credenciales ni acceso a AWS: terraform init -backend=false && terraform test

mock_provider "aws" {
  alias = "project"

  mock_resource "aws_iam_role" {
    defaults = {
      arn = "arn:aws:iam::123456789012:role/mock-role"
    }
  }

  mock_resource "aws_cloudwatch_log_group" {
    defaults = {
      arn = "arn:aws:logs:us-east-1:123456789012:log-group:mock-log-group"
    }
  }
}

variables {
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
}

run "a_sin_crear_el_ajuste_de_cuenta" {
  providers = { aws.project = aws.project }

  variables {
    api_gateway_account = { create = false }
  }

  assert {
    condition     = length(aws_api_gateway_account.this) == 0
    error_message = "Con create = false no debe crearse aws_api_gateway_account"
  }
  assert {
    condition     = length(aws_iam_role.api_gateway_cloudwatch) == 0 && length(aws_iam_role_policy.api_gateway_cloudwatch) == 0
    error_message = "Con create = false tampoco debe crearse el rol IAM ni su politica"
  }
  assert {
    condition     = length(aws_api_gateway_stage.this) == 1 && length(aws_cloudwatch_log_group.api_gateway) == 1
    error_message = "El resto del modulo (stage y log group) no debe cambiar"
  }
}

run "b_rol_externo_no_crea_rol_ni_politica" {
  providers = { aws.project = aws.project }

  variables {
    api_gateway_account = {
      create_role         = false
      cloudwatch_role_arn = "arn:aws:iam::123456789012:role/shared-apigw-cloudwatch"
    }
  }

  assert {
    condition     = length(aws_iam_role.api_gateway_cloudwatch) == 0 && length(aws_iam_role_policy.api_gateway_cloudwatch) == 0
    error_message = "Con rol externo el modulo no debe crear rol ni politica"
  }
  assert {
    condition     = length(aws_api_gateway_account.this) == 1 && aws_api_gateway_account.this[0].cloudwatch_role_arn == "arn:aws:iam::123456789012:role/shared-apigw-cloudwatch"
    error_message = "El ajuste de cuenta debe usar el rol externo"
  }
}

run "c_rol_externo_sin_logs_igual_configura_la_cuenta" {
  providers = { aws.project = aws.project }

  variables {
    api_config = {
      hub = {
        stage_name = "v1"
        logs       = { enabled = false }
        routes     = { "/health" = { integration_type = "MOCK" } }
      }
    }
    api_gateway_account = {
      create_role         = false
      cloudwatch_role_arn = "arn:aws:iam::123456789012:role/shared-apigw-cloudwatch"
    }
  }

  assert {
    condition     = length(aws_api_gateway_account.this) == 1 && length(aws_iam_role.api_gateway_cloudwatch) == 0
    error_message = "Un rol externo explicito no debe descartarse aunque ninguna API tenga logs habilitados"
  }
}

run "d_sin_logs_y_sin_crear_no_hay_nada" {
  providers = { aws.project = aws.project }

  variables {
    api_config = {
      hub = {
        stage_name = "v1"
        logs       = { enabled = false }
        routes     = { "/health" = { integration_type = "MOCK" } }
      }
    }
    api_gateway_account = { create = false }
  }

  assert {
    condition     = length(aws_api_gateway_account.this) == 0 && length(aws_iam_role.api_gateway_cloudwatch) == 0
    error_message = "Sin logs y con create = false no debe crearse nada"
  }
}

run "e_create_false_con_rol_existente_se_rechaza" {
  providers = { aws.project = aws.project }
  command   = plan

  variables {
    api_gateway_account = {
      create              = false
      create_role         = false
      cloudwatch_role_arn = "arn:aws:iam::123456789012:role/shared-apigw-cloudwatch"
    }
  }

  expect_failures = [var.api_gateway_account]
}

run "f_rol_externo_que_no_es_un_arn_se_rechaza" {
  providers = { aws.project = aws.project }
  command   = plan

  variables {
    api_gateway_account = {
      create_role         = false
      cloudwatch_role_arn = "shared-apigw-cloudwatch"
    }
  }

  expect_failures = [var.api_gateway_account]
}

run "g_rol_vacio_se_rechaza" {
  providers = { aws.project = aws.project }
  command   = plan

  variables {
    api_gateway_account = {
      create_role         = false
      cloudwatch_role_arn = ""
    }
  }

  expect_failures = [var.api_gateway_account]
}

run "h_create_role_false_sin_arn_se_rechaza" {
  providers = { aws.project = aws.project }
  command   = plan

  variables {
    api_gateway_account = { create_role = false }
  }

  expect_failures = [var.api_gateway_account]
}

run "i_create_role_true_con_arn_se_rechaza" {
  providers = { aws.project = aws.project }
  command   = plan

  variables {
    api_gateway_account = { cloudwatch_role_arn = "arn:aws:iam::123456789012:role/shared-apigw-cloudwatch" }
  }

  expect_failures = [var.api_gateway_account]
}

run "j_arn_iam_que_no_es_de_rol_se_rechaza" {
  providers = { aws.project = aws.project }
  command   = plan

  variables {
    api_gateway_account = {
      create_role         = false
      cloudwatch_role_arn = "arn:aws:iam::123456789012:policy/shared-apigw-cloudwatch"
    }
  }

  expect_failures = [var.api_gateway_account]
}
