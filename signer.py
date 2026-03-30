import boto3
import os
import json
from botocore.config import Config

aws_region = os.environ.get('AWS_REGION')
s3_client = boto3.client(
    's3',
    region_name=aws_region,
    endpoint_url=f"https://s3.{aws_region}.amazonaws.com",
    config=Config(signature_version='s3v4', s3={'addressing_style': 'virtual'})
)

def handler(event, context):
    # 1. Get the filename from the API request body
    body = json.loads(event.get('body', '{}'))
    file_name = os.path.basename(body.get('fileName', 'image.jpg'))
    content_type = body.get('contentType', 'image/jpeg')
    bucket_name = os.environ['UPLOAD_BUCKET']
    allowed_types = {'image/jpeg', 'image/png', 'image/webp'}

    try:
        if content_type not in allowed_types:
            return {
                'statusCode': 400,
                'headers': { 'Content-Type': 'application/json', 'Access-Control-Allow-Origin': '*' },
                'body': json.dumps({'error': 'Unsupported contentType'})
            }

        # 2. Generate a Presigned URL for a PUT operation
        # This URL will expire in 5 minutes (300 seconds)
        presigned_url = s3_client.generate_presigned_url(
            'put_object',
            Params={
                'Bucket': bucket_name,
                'Key': f"uploads/{file_name}"
            },
            ExpiresIn=300
        )

        return {
            'statusCode': 200,
            'headers': { 'Content-Type': 'application/json', 'Access-Control-Allow-Origin': '*' },
            'body': json.dumps({'uploadUrl': presigned_url, 'contentType': content_type})
        }
    except Exception as e:
        return {
            'statusCode': 500,
            'body': json.dumps({'error': str(e)})
        }