# El ARN del rol puede venir de un recurso creado en el mismo apply: desconocido en el plan.
# La creacion del rol y del ajuste de cuenta no puede depender del valor del ARN
# (si no, el plan falla con "Invalid count argument").
# Sin credenciales ni acceso a AWS: terraform init -backend=false && terraform test

mock_provider "aws" {}

run "a_arn_desconocido_en_el_plan" {
  command = plan

  module {
    source = "./tests/fixtures/unknown_arn"
  }

  assert {
    condition     = length(output.rest_api_ids) == 1
    error_message = "El plan debe poder construirse con un ARN de rol desconocido"
  }
}
