#!/usr/bin/env python3
"""
ChatGPT Project Sync Cleanup Script

Cleans up old files from OpenAI Assistants and S3 storage.
"""
import os
import sys
from datetime import datetime, timedelta

def cleanup_openai():
    """Clean up old OpenAI assistant files."""
    try:
        from openai import OpenAI
        client = OpenAI()

        # List files older than 7 days
        files = client.files.list()
        cutoff = datetime.now() - timedelta(days=7)

        deleted_count = 0
        for file in files.data:
            if file.purpose == "assistants" and "prismatic" in file.filename.lower():
                file_date = datetime.fromtimestamp(file.created_at)
                if file_date < cutoff:
                    client.files.delete(file.id)
                    print(f"Deleted: {file.filename} ({file.id})")
                    deleted_count += 1

        print(f"\nCleaned up {deleted_count} old files")
    except Exception as e:
        print(f"OpenAI cleanup failed: {e}")

def cleanup_s3():
    """Clean up old S3 files."""
    bucket = os.getenv("AWS_S3_BUCKET")
    if not bucket:
        return

    try:
        import boto3
        s3 = boto3.client('s3')

        response = s3.list_objects_v2(Bucket=bucket, Prefix="chatgpt-sync/")
        cutoff = datetime.now() - timedelta(days=30)

        for obj in response.get('Contents', []):
            if obj['LastModified'].replace(tzinfo=None) < cutoff:
                if 'latest.zip' not in obj['Key']:
                    s3.delete_object(Bucket=bucket, Key=obj['Key'])
                    print(f"Deleted S3: {obj['Key']}")
    except Exception as e:
        print(f"S3 cleanup failed: {e}")

if __name__ == "__main__":
    cleanup_openai()
    cleanup_s3()
