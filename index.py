import boto3
import importlib
import os
import uuid
from urllib.parse import unquote_plus

s3_client = boto3.client('s3')
dynamodb = boto3.resource('dynamodb')
table = dynamodb.Table(os.environ.get('METADATA_TABLE', 'ImageMetadata'))

def handler(event, context):
    for record in event['Records']:
        try:
            # 1. Get bucket name and file key from the S3 event
            source_bucket = record['s3']['bucket']['name']
            key = unquote_plus(record['s3']['object']['key'])
            destination_bucket = os.environ['DEST_BUCKET']
            source_bucket_owner = os.environ.get('SOURCE_BUCKET_OWNER')
            destination_bucket_owner = os.environ.get('DEST_BUCKET_OWNER')
            base_name = os.path.basename(key)
            download_path = f"/tmp/{uuid.uuid4()}-{base_name}"
            upload_path = f"/tmp/resized-{base_name}"

            download_args = {'ExpectedBucketOwner': source_bucket_owner} if source_bucket_owner else {}
            upload_args = {'ExpectedBucketOwner': destination_bucket_owner} if destination_bucket_owner else {}
            pil_image = importlib.import_module('PIL.Image')

            # 2. Download the image from S3 to Lambda's local /tmp storage
            s3_client.download_file(source_bucket, key, download_path, ExtraArgs=download_args)

            # 3. Process the image (Resize)
            with pil_image.open(download_path) as image:
                image.thumbnail((128, 128))
                image.save(upload_path)

            # 4. Upload the processed image to the destination bucket
            s3_client.upload_file(upload_path, destination_bucket, key, ExtraArgs=upload_args)

            # 5. Write metadata to DynamoDB
            table.put_item(
                Item={
                    'ImageID': str(uuid.uuid4()),
                    'OriginalKey': key,
                    'ProcessedBucket': destination_bucket,
                    'Status': 'Success'
                }
            )
        except Exception as e:
            print(f"Error processing record {record}: {e}")
            table.put_item(
                Item={
                    'ImageID': str(uuid.uuid4()),
                    'OriginalKey': record['s3']['object'].get('key', 'unknown'),
                    'ProcessedBucket': os.environ.get('DEST_BUCKET', ''),
                    'Status': f'Failed: {str(e)}'
                }
            )