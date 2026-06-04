#!/usr/bin/env python3
"""Quick MQTT broker connectivity test."""

import socket
import sys
import time

HOST = "192.168.220.60"
PORT = 1883
TOPIC = "issues/new"
TIMEOUT = 5

def tcp_reachable() -> bool:
    try:
        with socket.create_connection((HOST, PORT), timeout=TIMEOUT):
            return True
    except OSError as e:
        print(f"TCP check FAILED: {e}")
        return False

def mqtt_publish_subscribe() -> bool:
    try:
        import paho.mqtt.client as mqtt
    except ImportError:
        print("paho-mqtt not installed. Run: pip install paho-mqtt")
        return False

    received = []

    def on_connect(client, userdata, flags, reason_code, properties=None):
        if reason_code == 0:
            client.subscribe(TOPIC)
        else:
            print(f"MQTT connect rejected, code={reason_code}")

    def on_message(client, userdata, msg):
        received.append(msg.payload.decode())
        client.disconnect()

    client = mqtt.Client(mqtt.CallbackAPIVersion.VERSION2, client_id="mqtt_test_probe")
    client.on_connect = on_connect
    client.on_message = on_message

    try:
        client.connect(HOST, PORT, keepalive=30)
    except Exception as e:
        print(f"MQTT connect FAILED: {e}")
        return False

    payload = '{"title":"MQTT Test","message":"Broker is working"}'
    client.loop_start()
    time.sleep(1)
    if client.is_connected():
        client.publish(TOPIC, payload)
        deadline = time.time() + TIMEOUT
        while time.time() < deadline and not received:
            time.sleep(0.2)
    client.loop_stop()
    client.disconnect()

    if received:
        print(f"MQTT publish/subscribe OK: {received[0]}")
        return True
    print("MQTT connected but no message echoed (broker may not loop back; publish still OK)")
    return client.is_connected()

def main() -> int:
    print(f"Testing MQTT at {HOST}:{PORT} topic={TOPIC}\n")

    print("1) Mosquitto CLI (optional)")
    import shutil
    for cmd in ("mosquitto_pub", "mosquitto", "mosquitto_sub"):
        path = shutil.which(cmd)
        print(f"   {cmd}: {'FOUND at ' + path if path else 'NOT installed'}")

    print("\n2) Python paho-mqtt")
    try:
        import paho.mqtt  # noqa: F401
        print("   paho-mqtt: INSTALLED")
    except ImportError:
        print("   paho-mqtt: NOT installed (pip install paho-mqtt)")
        return 1

    print("\n3) TCP port 1883")
    if tcp_reachable():
        print(f"   Port {PORT} on {HOST}: REACHABLE")
    else:
        print(f"   Port {PORT} on {HOST}: NOT REACHABLE")
        print("\nResult: INCORRECT / broker not reachable from this PC.")
        print("Fix: start broker, verify IP, same Wi-Fi, firewall allows 1883.")
        return 2

    print("\n4) MQTT connect + publish")
    ok = mqtt_publish_subscribe()
    if ok:
        print("\nResult: CORRECT — MQTT broker is up and accepting connections.")
        return 0
    print("\nResult: INCORRECT — TCP works but MQTT handshake failed.")
    return 3

if __name__ == "__main__":
    sys.exit(main())
