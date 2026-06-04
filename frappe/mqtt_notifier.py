"""
ERPNext/Frappe — publish MQTT when an Issue is assigned to an employee.

Install on your bench site:
  1. Copy this file into your custom app, e.g.:
     apps/your_app/your_app/utils/mqtt_notifier.py
  2. Add hooks in hooks.py (see hooks_example.py).
  3. Set MQTT settings in site_config.json or frappe.conf:
       "mqtt_broker_host": "192.168.220.60",
       "mqtt_broker_port": 1883
  4. pip install paho-mqtt on the bench server (in env):
       bench pip install paho-mqtt

Requires Employee.user_id linked to the assigned user (e.g. HR-EMP-00001, HR-EMP-00002).
"""

from __future__ import annotations

import json

import frappe


def get_mqtt_settings() -> tuple[str, int]:
    host = frappe.conf.get("mqtt_broker_host", "192.168.220.60")
    port = int(frappe.conf.get("mqtt_broker_port", 1883))
    return host, port


def employee_id_for_user(user: str | None) -> str | None:
    if not user:
        return None
    return frappe.db.get_value("Employee", {"user_id": user}, "name")


def publish_user_notification(
    employee_id: str,
    title: str,
    message: str,
    issue_id: str | None = None,
) -> None:
    try:
        import paho.mqtt.publish as publish
    except ImportError:
        frappe.log_error("Install paho-mqtt: bench pip install paho-mqtt")
        return

    host, port = get_mqtt_settings()
    topic = f"user/{employee_id}"
    payload = json.dumps(
        {
            "title": title,
            "message": message,
            "issue_id": issue_id,
        }
    )

    publish.single(topic, payload=payload, hostname=host, port=port)
    frappe.logger().info(f"MQTT published to {topic}: {payload}")


def on_issue_update(doc, method=None):
    """Hook: Issue on_update — notify assignee when assigned_to changes."""
    if not doc.assigned_to:
        return

    if doc.get_doc_before_save() and doc.get_doc_before_save().assigned_to == doc.assigned_to:
        return

    employee_id = employee_id_for_user(doc.assigned_to)
    if not employee_id:
        frappe.log_error(
            title="MQTT: no employee for user",
            message=f"No Employee linked to user {doc.assigned_to}",
        )
        return

    publish_user_notification(
        employee_id=employee_id,
        title="Issue Assigned",
        message=f"Issue {doc.name} assigned to you",
        issue_id=doc.name,
    )


@frappe.whitelist()
def send_test_notification(employee_id: str, title: str, message: str, issue_id: str = ""):
    """Call from Desk or REST to test: only whitelisted for System Manager."""
    frappe.only_for("System Manager")
    publish_user_notification(
        employee_id=employee_id,
        title=title,
        message=message,
        issue_id=issue_id or None,
    )
    return {"ok": True, "topic": f"user/{employee_id}"}
