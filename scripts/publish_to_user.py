#!/usr/bin/env python3
"""Publish a test notification to user/{employee_id}."""

import argparse
import json
import sys

try:
    import paho.mqtt.publish as publish
except ImportError:
    print("Install: pip install paho-mqtt")
    sys.exit(1)

DEFAULT_HOST = "192.168.220.60"
DEFAULT_PORT = 1883


def main() -> None:
    parser = argparse.ArgumentParser(description="Send user-specific MQTT notification")
    parser.add_argument("employee_id", help="Target employee ID, e.g. HR-EMP-00002")
    parser.add_argument("--host", default=DEFAULT_HOST)
    parser.add_argument("--port", type=int, default=DEFAULT_PORT)
    parser.add_argument("--title", default="Issue Assigned")
    parser.add_argument("--message", default="New issue assigned to you")
    parser.add_argument("--issue-id", default="ISS-0001")
    args = parser.parse_args()

    topic = f"user/{args.employee_id.upper()}"
    payload = json.dumps(
        {
            "title": args.title,
            "message": args.message,
            "issue_id": args.issue_id,
        }
    )
    publish.single(topic, payload=payload, hostname=args.host, port=args.port)
    print(f"Published to {topic}")
    print(payload)


if __name__ == "__main__":
    main()
