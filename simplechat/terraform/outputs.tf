output "aws_account_id" {
  description = "ID de la cuenta de AWS del despliegue (ocultarlo si es necesario al compartirlo)"
  value       = data.aws_caller_identity.current.account_id
}

output "aws_region" {
  description = "Región del despliegue"
  value       = data.aws_region.current.region
}

output "cloudfront_url" {
  description = "URL pública de la aplicación (CloudFront)"
  value       = "https://${aws_cloudfront_distribution.website.domain_name}"
}

output "api_gateway_url" {
  description = "URL de la etapa de API Gateway"
  value       = "${aws_api_gateway_stage.prod.invoke_url}/"
}

output "chat_api_endpoint" {
  description = "URL de la API del chat que usa la interfaz"
  value       = local.chat_api_endpoint
}

output "model_id" {
  description = "ID del modelo de Bedrock que invoca Lambda"
  value       = var.model_id
}

output "chat_lambda_function_name" {
  description = "Nombre de la función Lambda del chat para revisar registros y realizar pruebas"
  value       = aws_lambda_function.chat.function_name
}

output "user_pool_id" {
  description = "ID del grupo de usuarios de Cognito"
  value       = aws_cognito_user_pool.chatbot.id
}

output "user_pool_client_id" {
  description = "ID de cliente del grupo de usuarios de Cognito"
  value       = aws_cognito_user_pool_client.chatbot.id
}

output "website_bucket_name" {
  description = "Nombre del bucket S3 para los archivos de la interfaz"
  value       = aws_s3_bucket.website.bucket
}

output "cloudfront_distribution_id" {
  description = "ID de la distribución de CloudFront para invalidar la caché y otras operaciones"
  value       = aws_cloudfront_distribution.website.id
}
