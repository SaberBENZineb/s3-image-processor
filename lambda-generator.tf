# 1. Zip the Python code
data "archive_file" "signer_zip" {
  type        = "zip"
  source_file = "${path.module}/signer.py"
  output_path = "${path.module}/signer.zip"
}

# 2. Create the Lambda Function
resource "aws_lambda_function" "url_generator" {
  function_name = "${var.project_name}-url-generator"
  role          = aws_iam_role.lambda_exec.arn
  handler       = "signer.handler"
  runtime       = "python3.12"

  filename         = data.archive_file.signer_zip.output_path
  source_code_hash = data.archive_file.signer_zip.output_base64sha256
  environment {
    variables = {
      UPLOAD_BUCKET = aws_s3_bucket.source_bucket.bucket
    }
  }
}

# Permission for API Gateway to call Lambda
resource "aws_lambda_permission" "api_gw" {
  statement_id  = "AllowExecutionFromAPIGateway"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.url_generator.function_name
  principal     = "apigateway.amazonaws.com"
  source_arn    = "${aws_api_gateway_rest_api.image_api.execution_arn}/*/*"
}