# ------------------------------------------------------------
# Autenticación: grupo de usuarios de Amazon Cognito
# ------------------------------------------------------------
resource "aws_cognito_user_pool" "chatbot" {
  name = "${var.project_name}-user-pool"

  # Usar el correo electrónico para iniciar sesión.
  username_attributes      = ["email"]
  auto_verified_attributes = ["email"]

  # Desactivar el registro autónomo.
  # Crear usuarios con aws_cognito_user solo para las direcciones de allowed_emails.
  admin_create_user_config {
    allow_admin_create_user_only = true

    # Correo de invitación (la contraseña temporal caduca a los siete días de forma predeterminada)
    invite_message_template {
      email_subject = "simplechat: temporary password"
      email_message = "Your username is {username} and temporary password is {####}"
      sms_message   = "Your username is {username} and temporary password is {####}"
    }
  }

  password_policy {
    minimum_length    = 8
    require_lowercase = true
    require_uppercase = true
    require_numbers   = true
    require_symbols   = false
  }

  # Al cambiar la dirección de correo que sirve como nombre de usuario,
  # mantener activa la anterior hasta verificar la nueva.
  user_attribute_update_settings {
    attributes_require_verification_before_update = ["email"]
  }

  account_recovery_setting {
    recovery_mechanism {
      name     = "verified_email"
      priority = 1
    }
  }

  verification_message_template {
    default_email_option = "CONFIRM_WITH_CODE"
    email_subject        = "Verify your new account"
    email_message        = "The verification code to your new account is {####}"
  }

  schema {
    name                = "email"
    attribute_data_type = "String"
    required            = true
    mutable             = true

    string_attribute_constraints {
      min_length = 0
      max_length = 2048
    }
  }
}

# Usuarios autorizados (allowed_emails en terraform.tfvars)
# Cognito envía al nuevo usuario una invitación con una contraseña temporal.
# El usuario elige una contraseña nueva al iniciar sesión por primera vez.
# Mantener las contraseñas fuera de Terraform porque quedarían en texto claro en el estado.
resource "aws_cognito_user" "allowed" {
  count = length(var.allowed_emails)

  user_pool_id             = aws_cognito_user_pool.chatbot.id
  username                 = var.allowed_emails[count.index]
  desired_delivery_mediums = ["EMAIL"]

  attributes = {
    email          = var.allowed_emails[count.index]
    email_verified = true
  }
}

resource "aws_cognito_user_pool_client" "chatbot" {
  name         = "${var.project_name}-client"
  user_pool_id = aws_cognito_user_pool.chatbot.id

  generate_secret = false # Los clientes web (SPA) no usan un secreto de cliente.

  # La interfaz inicia sesión mediante Amplify y SRP.
  # Dejar desactivada la autenticación directa con contraseña (USER_PASSWORD_AUTH).
  # No se usan la interfaz alojada de Cognito ni OAuth.
  explicit_auth_flows = [
    "ALLOW_USER_SRP_AUTH",
    "ALLOW_REFRESH_TOKEN_AUTH",
  ]
  supported_identity_providers = ["COGNITO"]

  # No revelar si el usuario existe cuando falla el inicio de sesión.
  # Así se impide que terceros comprueben qué correos están registrados.
  prevent_user_existence_errors = "ENABLED"

  # Cognito exige el atributo email. Mantenerlo entre los atributos modificables.
  # user_attribute_update_settings controla los cambios de este atributo.
  read_attributes  = ["email", "email_verified", "name", "phone_number"]
  write_attributes = ["email", "name", "phone_number"]
}
