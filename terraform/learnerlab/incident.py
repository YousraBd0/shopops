"""Lambda ShopOps : recoit une alarme CloudWatch via SNS,
l'enregistre dans DynamoDB (shopops-incidents) et archive un rapport JSON dans S3."""
import json
import os
import uuid
from datetime import datetime, timezone

import boto3

dynamodb = boto3.resource("dynamodb")
s3 = boto3.client("s3")

TABLE_NAME = os.environ["TABLE_NAME"]
BUCKET = os.environ["BUCKET"]


def handler(event, context):
    table = dynamodb.Table(TABLE_NAME)
    saved = []

    for record in event.get("Records", []):
        raw = record["Sns"]["Message"]
        try:
            msg = json.loads(raw)  # message d'une vraie alarme CloudWatch
        except json.JSONDecodeError:
            msg = {"Message": raw}  # message texte (test manuel)

        now = datetime.now(timezone.utc)
        incident = {
            "id": str(uuid.uuid4()),
            "timestamp": now.isoformat(),
            "alarm": msg.get("AlarmName", "unknown"),
            "state": msg.get("NewStateValue", "unknown"),
            "reason": msg.get("NewStateReason", msg.get("Message", "")),
        }

        # 1) journalisation dans DynamoDB
        table.put_item(Item=incident)

        # 2) rapport JSON archive dans S3
        key = f"incidents/{now:%Y/%m/%d}/{incident['id']}.json"
        s3.put_object(
            Bucket=BUCKET,
            Key=key,
            Body=json.dumps({**incident, "raw": msg}, indent=2),
            ContentType="application/json",
        )
        saved.append(incident["id"])

    return {"saved": saved}