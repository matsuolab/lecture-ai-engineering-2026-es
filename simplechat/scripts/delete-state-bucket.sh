#!/usr/bin/env bash
# ------------------------------------------------------------
# Eliminar el bucket S3 del estado de Terraform al terminar el ejercicio.
#
# Uso (desde la raíz del repositorio):
#   ./scripts/delete-state-bucket.sh
#
# - Ejecuta primero terraform destroy.
#   El script termina sin borrar nada si el estado aún registra recursos.
# - Se borran permanentemente todas las versiones del bucket.
# ------------------------------------------------------------
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TF_DIR="${SCRIPT_DIR}/../terraform"

REGION="${AWS_REGION:-us-east-1}"
ACCOUNT_ID="$(aws sts get-caller-identity --query Account --output text)"
BUCKET="${STATE_BUCKET:-simplechat-tfstate-${ACCOUNT_ID}-${REGION}}"

echo "Cuenta AWS : ${ACCOUNT_ID}"
echo "Bucket de estado : ${BUCKET}"
echo

if ! aws s3api head-bucket --bucket "${BUCKET}" --expected-bucket-owner "${ACCOUNT_ID}" >/dev/null 2>&1; then
  echo "No se encontró el bucket. No hay nada que eliminar."
  exit 0
fi

# Comprobar si el estado todavía registra recursos.
if [ -z "${SKIP_STATE_CHECK:-}" ]; then
  REMAINING="$(terraform -chdir="${TF_DIR}" state list 2>/dev/null || echo "__ERROR__")"
  if [ "${REMAINING}" = "__ERROR__" ]; then
    echo "No se pudo ejecutar terraform state list."
    echo "Ejecuta terraform init -backend-config=backend.hcl en el directorio terraform y vuelve a intentarlo."
    exit 1
  fi
  if [ -n "${REMAINING}" ]; then
    echo "Quedan recursos en el estado. Ejecuta primero terraform destroy:"
    echo "${REMAINING}"
    exit 1
  fi
  echo "El estado no contiene recursos administrados."
fi

read -r -p "Escribe el nombre del bucket para borrarlo: " ANSWER
if [ "${ANSWER}" != "${BUCKET}" ]; then
  echo "Operación cancelada porque el nombre no coincide."
  exit 1
fi

# Eliminar todas las versiones y los marcadores de borrado, y luego el bucket.
for KIND in Versions DeleteMarkers; do
  while :; do
    COUNT="$(aws s3api list-object-versions --bucket "${BUCKET}" --max-items 500 \
      --query "length(${KIND} || \`[]\`)" --output text)"
    [ "${COUNT}" = "0" ] && break
    aws s3api delete-objects --bucket "${BUCKET}" --delete "$(aws s3api list-object-versions \
      --bucket "${BUCKET}" --max-items 500 \
      --query "{Objects: ${KIND}[].{Key: Key, VersionId: VersionId}, Quiet: \`true\`}" --output json)" >/dev/null
    echo "${KIND}: Se eliminaron ${COUNT} elementos."
  done
done

aws s3api delete-bucket --bucket "${BUCKET}" --region "${REGION}"
rm -f "${TF_DIR}/backend.hcl"
echo "Se eliminó el bucket ${BUCKET}."
