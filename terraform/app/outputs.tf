output "api_url" {
  description = "Base URL of the items API"
  value       = "http://${aws_apigatewayv2_api.items.id}.execute-api.localhost.floci.io:4566"
}

output "table_name" {
  description = "Name of the DynamoDB table"
  value       = aws_dynamodb_table.items.name
}

output "function_name" {
  description = "Name of the Lambda function"
  value       = aws_lambda_function.api.function_name
}
