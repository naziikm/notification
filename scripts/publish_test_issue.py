#!/usr/bin/env python3
"""Publish a test message to issues/new without mosquitto_pub."""

import argparse
import json
import sys

try:
    import paho.mqtt.publish as publish
except ImportError:
    print("Install dependency: pip install paho-mqtt")
    sys.exit(1)

DEFAULT_HOST = "192.168.220.60"
DEFAULT_PORT = 1883
DEFAULT_TOPIC = "issues/new"


def main() -> None:
    parser = argparse.ArgumentParser(description="Publish a test MQTT issue message")
    parser.add_argument("--host", default=DEFAULT_HOST)
    parser.add_argument("--port", type=int, default=DEFAULT_PORT)
    parser.add_argument("--topic", default=DEFAULT_TOPIC)
    parser.add_argument("--title", default="New Issue")
    parser.add_argument("--message", default="Printer not working")
    args = parser.parse_args()

    payload = json.dumps({"title": args.title, "message": args.message})
    publish.single(
        args.topic,
        payload=payload,
        hostname=args.host,
        port=args.port,
    )
    print(f"Published to {args.topic} on {args.host}:{args.port}")
    print(payload)


if __name__ == "__main__":
    main()
