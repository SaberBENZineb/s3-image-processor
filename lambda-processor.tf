data "aws_caller_identity" "current" {}

# 1. Zip the Python code
data "archive_file" "lambda_zip" {
  type        = "zip"
  source_file = "${path.module}/index.py"
  output_path = "${path.module}/lambda_function.zip"
}

# 2. Create the IAM Role
resource "aws_iam_role" "lambda_exec" {
  name = "${var.project_name}-lambda-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Action = "sts:AssumeRole"
      Effect = "Allow"
      Principal = {
        Service = "lambda.amazonaws.com"
      }
    }]
  })
}

# 3. Public Pillow layer pre-compiled for Amazon Linux (Python 3.12, eu-west-3)
locals {
  pillow_layer_arn = "arn:aws:lambda:"
}

# 4. Create the Lambda Function
resource "aws_lambda_function" "image_processor" {
  function_name = var.project_name
  role          = aws_iam_role.lambda_exec.arn
  handler       = "index.handler"
  runtime       = "python3.12"
  timeout       = 30
  memory_size   = 512
  layers           = [local.pillow_layer_arn]
  filename         = data.archive_file.lambda_zip.output_path
  source_code_hash = data.archive_file.lambda_zip.output_base64sha256

  environment {
    variables = {
      DEST_BUCKET         = aws_s3_bucket.dest_bucket.bucket
      SOURCE_BUCKET_OWNER = data.aws_caller_identity.current.account_id
      DEST_BUCKET_OWNER   = data.aws_caller_identity.current.account_id
      METADATA_TABLE      = aws_dynamodb_table.image_metadata.name
    }
  }
}

# 5. Grant S3 permission to invoke Lambda
resource "aws_iam_role_policy" "lambda_permissions" {
  name = "ImageProcessorPermissions"
  role = aws_iam_role.lambda_exec.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action   = ["s3:GetObject"]
        Effect   = "Allow"
        Resource = "${aws_s3_bucket.source_bucket.arn}/*"
      },
      {
        Action   = ["s3:PutObject"]
        Effect   = "Allow"
        Resource = "${aws_s3_bucket.source_bucket.arn}/uploads/*"
      },
      {
        Action   = ["s3:PutObject"]
        Effect   = "Allow"
        Resource = "${aws_s3_bucket.dest_bucket.arn}/*"
      },
      {
        Action   = ["dynamodb:PutItem"]
        Effect   = "Allow"
        Resource = aws_dynamodb_table.image_metadata.arn
      }
    ]
  })
}

resource "aws_lambda_permission" "allow_bucket" {
  statement_id  = "AllowExecutionFromS3Bucket"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.image_processor.function_name
  principal     = "s3.amazonaws.com"
  source_arn    = aws_s3_bucket.source_bucket.arn
}