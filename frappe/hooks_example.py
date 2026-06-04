# Add to your custom Frappe app's hooks.py:

doc_events = {
    "Issue": {
        "on_update": "your_app.utils.mqtt_notifier.on_issue_update",
    },
}

# site_config.json (bench):
# {
#   "mqtt_broker_host": "192.168.220.60",
#   "mqtt_broker_port": 1883
# }
