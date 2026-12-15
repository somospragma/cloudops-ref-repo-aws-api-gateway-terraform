# Ejemplo: REST API con VPC link V2 hacia un ALB privado

Despliega una REST API regional con dos rutas:

| Ruta | Integración | Autenticación |
|---|---|---|
| `GET /health` | MOCK (`{"status":"ok"}`), sin backend | API key + firma IAM |
| `ANY /api/{proxy+}` | VPC link V2 → ALB interno; el sub-path se reenvía tal cual | API key + firma IAM |

El módulo crea el VPC link V2 y su security group de salida hacia las subredes del ALB.

## Requisitos previos (los entrega otra IaC)
- VPC con subredes privadas para el VPC link (`vpc_link_subnet_ids`).
- ALB interno con un listener HTTP en el puerto 80 (`alb_arn`, `alb_cidr_blocks`).
- El security group del ALB debe admitir entrada en el puerto 80 desde el security group del VPC link
  (output `vpc_link_v2_security_group_ids`).

## Uso
```bash
cp terraform.tfvars.example terraform.tfvars   # el .gitignore excluye *.tfvars
terraform init
terraform plan  -var profile=<profile>
terraform apply -var profile=<profile>
```
`terraform.tfvars.example` trae valores ficticios: reemplaza cuenta, VPC, subredes, ALB y `backend_url`.

## Prueba
```bash
KEY=$(aws apigateway get-api-key --api-key <api_key_id> --include-value --query value --output text)
curl --aws-sigv4 "aws:amz:us-east-1:execute-api" --user "$AWS_ACCESS_KEY_ID:$AWS_SECRET_ACCESS_KEY" \
  -H "x-amz-security-token: $AWS_SESSION_TOKEN" -H "x-api-key: $KEY" <invoke_url>/api/cualquier/ruta
```
