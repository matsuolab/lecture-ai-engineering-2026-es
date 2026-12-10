#!/usr/bin/env bash
# ------------------------------------------------------------
# Crear el bucket S3 del estado de Terraform y escribir terraform/backend.hcl.
#
# Uso (desde la raíz del repositorio):
#   ./scripts/setup-state-bucket.sh
#
# - Reutiliza el bucket si ya existe, comprueba su configuración y escribe backend.hcl.
#   Vuelve a ejecutar el script al retomar el trabajo en un Codespace nuevo.
# - Usa la variable AWS_REGION. El valor predeterminado es us-east-1.
# ------------------------------------------------------------
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TF_DIR="${SCRIPT_DIR}/../terraform"

REGION="${AWS_REGION:-us-east-1}"
STATE_KEY="simplechat/terraform.tfstate"

ACCOUNT_ID="$(aws sts get-caller-identity --query Account --output text)"
CALLER_ARN="$(aws sts get-caller-identity --query Arn --output text)"
BUCKET="${STATE_BUCKET:-simplechat-tfstate-${ACCOUNT_ID}-${REGION}}"

# Ocultar el nombre de sesión SSO al final del ARN porque puede incluir un correo.
CALLER_ROLE="${CALLER_ARN}"
if [[ "${CALLER_ARN}" == *":assumed-role/"*/* ]]; then
  CALLER_ROLE="${CALLER_ARN%/*}/(nombre de sesión oculto)"
fi

echo "Cuenta AWS : ${ACCOUNT_ID}"
echo "Rol de ejecución     : ${CALLER_ROLE}"
echo "Región     : ${REGION}"
echo "Bucket de estado : ${BUCKET}"
echo

if aws s3api head-bucket --bucket "${BUCKET}" --expected-bucket-owner "${ACCOUNT_ID}" >/dev/null 2>&1; then
  echo "El bucket ya existe. Se comprueba su configuración."
else
  echo "Creando el bucket."
  if [ "${REGION}" = "us-east-1" ]; then
    aws s3api create-bucket --bucket "${BUCKET}" --region "${REGION}" >/dev/null
  else
    aws s3api create-bucket --bucket "${BUCKET}" --region "${REGION}" \
      --create-bucket-configuration "LocationConstraint=${REGION}" >/dev/null
  fi
  aws s3api wait bucket-exists --bucket "${BUCKET}" --expected-bucket-owner "${ACCOUNT_ID}"
fi

# Bloquear el acceso público.
aws s3api put-public-access-block --bucket "${BUCKET}" \
  --public-access-block-configuration \
  "BlockPublicAcls=true,IgnorePublicAcls=true,BlockPublicPolicy=true,RestrictPublicBuckets=true"

# Activar las versiones para poder restaurar el estado anterior si se daña.
aws s3api put-bucket-versioning --bucket "${BUCKET}" \
  --versioning-configuration Status=Enabled

# Cifrado en reposo (SSE-S3)
aws s3api put-bucket-encryption --bucket "${BUCKET}" \
  --server-side-encryption-configuration \
  '{"Rules":[{"ApplyServerSideEncryptionByDefault":{"SSEAlgorithm":"AES256"},"BucketKeyEnabled":true}]}'

# Exigir HTTPS.
aws s3api put-bucket-policy --bucket "${BUCKET}" --policy "$(cat <<EOF
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Sid": "DenyInsecureTransport",
      "Effect": "Deny",
      "Principal": "*",
      "Action": "s3:*",
      "Resource": ["arn:aws:s3:::${BUCKET}", "arn:aws:s3:::${BUCKET}/*"],
      "Condition": {"Bool": {"aws:SecureTransport": "false"}}
    }
  ]
}
EOF
)"

aws s3api put-bucket-tagging --bucket "${BUCKET}" \
  --tagging 'TagSet=[{Key=Project,Value=simplechat},{Key=Purpose,Value=terraform-state}]'

# Escribir la configuración del backend para Terraform.
cat > "${TF_DIR}/backend.hcl" <<EOF
bucket       = "${BUCKET}"
key          = "${STATE_KEY}"
region       = "${REGION}"
encrypt      = true
use_lockfile = true
EOF

echo
echo "Se creó terraform/backend.hcl:"
cat "${TF_DIR}/backend.hcl"
echo
echo "En el directorio terraform, ejecuta:"
echo "  terraform init -backend-config=backend.hcl"
