variable "aws_region" {
  description = "Región de AWS del despliegue"
  type        = string
  default     = "us-east-1"
}

variable "allowed_account_ids" {
  description = "ID de las cuentas de AWS permitidas para el despliegue. null quita la restricción."
  type        = list(string)
  default     = null
}

variable "allowed_emails" {
  description = "Correos autorizados. Las demás direcciones no pueden registrarse ni iniciar sesión."
  type        = list(string)

  validation {
    condition     = length(var.allowed_emails) > 0
    error_message = "Indica al menos un correo de acceso en allowed_emails."
  }

  validation {
    condition     = alltrue([for e in var.allowed_emails : can(regex("^[^@\\s]+@[^@\\s]+\\.[^@\\s]+$", e))])
    error_message = "Escribe un correo válido en allowed_emails (por ejemplo, name@example.ac.jp)."
  }

  validation {
    condition     = alltrue([for e in var.allowed_emails : !endswith(lower(e), "@example.com")])
    error_message = "Sustituye en allowed_emails la dirección de ejemplo (@example.com) por la tuya."
  }

  validation {
    condition     = length(distinct([for e in var.allowed_emails : lower(e)])) == length(var.allowed_emails)
    error_message = "Elimina las direcciones duplicadas de allowed_emails."
  }
}

variable "project_name" {
  description = "Nombre del proyecto para los prefijos de recursos y las etiquetas (minúsculas ASCII, dígitos y guiones)"
  type        = string
  default     = "simplechat"

  validation {
    condition     = can(regex("^[a-z0-9-]{3,20}$", var.project_name))
    error_message = "Usa entre 3 y 20 minúsculas, dígitos o guiones en project_name."
  }
}

variable "model_id" {
  description = "ID del modelo de Bedrock que invoca Lambda (ID del perfil de inferencia)"
  type        = string
  default     = "us.amazon.nova-lite-v1:0"
}

# Temporal para la clase 07. No se usa en el proyecto final.
# El rol compartido se elimina después de la fecha límite de la tarea.
variable "shared_bedrock_role_arn" {
  description = "Rol compartido de Bedrock que usa Lambda si Bedrock no está disponible en la cuenta (vacío para desactivarlo)"
  type        = string
  default     = "arn:aws:iam::801829805030:role/simplechat-shared-bedrock"
}

variable "lambda_timeout_seconds" {
  description = "Tiempo límite de la Lambda del chat en segundos"
  type        = number
  default     = 30
}

variable "log_retention_days" {
  description = "Días de retención de los registros de Lambda en CloudWatch Logs"
  type        = number
  default     = 7
}
