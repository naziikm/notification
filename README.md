# ERPNext Push Notifications (Flutter + MQTT)

Per-user MQTT notifications integrated with ERPNext/Frappe at **http://3.81.88.84/**.

## Your employees

| Name   | Employee ID    | MQTT topic              |
|--------|----------------|-------------------------|
| naziya | HR-EMP-00001   | `user/HR-EMP-00001`     |
| areeb  | HR-EMP-00002   | `user/HR-EMP-00002`     |

## Configuration

| File | Value |
|------|--------|
| `lib/config/frappe_config.dart` | `http://3.81.88.84` |
| `lib/config/mqtt_config.dart` | Broker `192.168.220.60:1883` |

## ERPNext setup (required)

On each Employee record in ERPNext:

1. **naziya** → ID `HR-EMP-00001` → set **User ID** to naziya's login email
2. **areeb** → ID `HR-EMP-00002` → set **User ID** to areeb's login email

Without **User ID**, login will fail with "No Employee linked to user".

## Test flow

1. **Phone A** — login as **naziya** → subscribes to `user/HR-EMP-00001`
2. **Phone B** — login as **areeb** → subscribes to `user/HR-EMP-00002`
3. On Phone A → **Send Notification** → target `HR-EMP-00002` → only areeb's phone gets it

From PC:

```powershell
python scripts\publish_to_user.py HR-EMP-00002
```

## Run app

```powershell
flutter run
```

Login at: http://3.81.88.84/

## ERPNext server hook

Copy `frappe/mqtt_notifier.py` to your bench app. When an Issue is assigned, it publishes to `user/HR-EMP-00001` (or the assignee's employee ID).
