# ERPNext Push Notifications (Flutter + MQTT)

Per-user MQTT push notifications integrated with ERPNext/Frappe.

| Service | Config location | Reachable from |
|---------|-----------------|----------------|
| **ERPNext / Frappe** | `lib/config/frappe_config.dart` | Anywhere (internet) |
| **MQTT broker (Mosquitto)** | `lib/config/mqtt_config.dart` | Same Wi‑Fi / LAN (unless broker is on a public server) |

Each employee subscribes to their own topic. Messages published to one topic never reach other users.

## Topic format

| Employee ID (from ERPNext) | MQTT topic |
|----------------------------|------------|
| `{employee_id}` | `user/{employee_id}` |

Examples: `user/HR-EMP-00001`, `user/HR-EMP-00002`

## Architecture

```
┌─────────────────┐     login      ┌──────────────────┐
│  Flutter app    │ ─────────────► │  ERPNext/Frappe  │
│  (Android)      │                │  (your site URL) │
└────────┬────────┘                └──────────────────┘
         │ gets Employee ID from ERPNext
         │ subscribes to user/{employee_id}
         ▼
┌─────────────────┐     publish    ┌──────────────────┐
│  MQTT broker    │ ◄───────────── │  ERPNext hook /  │
│  (Mosquitto)    │                │  test scripts    │
└────────┬────────┘                └──────────────────┘
         │ push notification
         ▼
┌─────────────────┐
│  Employee phone │  (same Wi‑Fi as broker, if broker is on LAN)
└─────────────────┘
```

---

# MQTT Setup (Complete Guide)

This section covers installing, configuring, and verifying the Mosquitto MQTT broker on Windows.

### What MQTT does in this project

- Each logged-in employee subscribes to **`user/{employee_id}`**.
- When ERPNext assigns an issue (or you send a test message), a JSON payload is **published** to that topic.
- Only the phone subscribed to that topic shows the notification.

Example payload:

```json
{
  "title": "Issue Assigned",
  "message": "Printer issue assigned to you",
  "issue_id": "ISS-0001"
}
```

---

## Step 1 — Install Mosquitto (Windows)

### Option A: Installer (recommended)

1. Download from [https://mosquitto.org/download/](https://mosquitto.org/download/)
2. Run the installer (default path: `C:\Program Files\Mosquitto\`)
3. Check **"Install as Windows Service"** during setup so Mosquitto starts automatically.

### Option B: winget

```powershell
winget install EclipseFoundation.Mosquitto
```

### Verify installation

```powershell
Get-Service Mosquitto
```

Expected: `Status: Running`

---

## Step 2 — Configure Mosquitto

The broker must listen on **all interfaces** (not just localhost) so phones on Wi‑Fi can connect.

### Required settings in `mosquitto.conf`

File location: `C:\Program Files\Mosquitto\mosquitto.conf`

Add these lines at the **end** of the file:

```conf
# Push Noti — listen on LAN, allow app connections without auth (dev/LAN only)
listener 1883
allow_anonymous true
```

| Setting | Purpose |
|---------|---------|
| `listener 1883` | Accept MQTT connections on port 1883 on all network interfaces (`0.0.0.0`) |
| `allow_anonymous true` | Allow connections without username/password (fine for trusted LAN; use auth in production) |

Reference snippet is also in `scripts/mosquitto_push_noti.conf`.

### Install config automatically (Run as Administrator)

```powershell
cd <project-root>
.\scripts\install_mosquitto_config.ps1
```

Or manually:

1. Open **Notepad as Administrator**
2. Open `C:\Program Files\Mosquitto\mosquitto.conf`
3. Paste the two lines above at the bottom
4. Save

### Restart Mosquitto

```powershell
Restart-Service Mosquitto
```

Or:

```powershell
net stop Mosquitto
net start Mosquitto
```

---

## Step 3 — Windows Firewall

Allow inbound TCP **1883** so phones can reach the broker.

### PowerShell (Administrator)

```powershell
New-NetFirewallRule -DisplayName "MQTT Mosquitto 1883" -Direction Inbound -Protocol TCP -LocalPort 1883 -Action Allow
```

### GUI

1. **Windows Security** → **Firewall & network protection** → **Advanced settings**
2. **Inbound Rules** → **New Rule**
3. Port → TCP → **1883** → Allow

---

## Step 4 — Verify the broker is running

### Check service

```powershell
Get-Service Mosquitto
```

### Check port is listening on all interfaces

```powershell
netstat -an | findstr ":1883"
```

**Correct** (broker reachable from LAN):

```
TCP    0.0.0.0:1883           0.0.0.0:0              LISTENING
```

**Wrong** (localhost only — phones cannot connect):

```
TCP    127.0.0.1:1883         0.0.0.0:0              LISTENING
```

If you only see `127.0.0.1`, add `listener 1883` to `mosquitto.conf` and restart the service.

### Find your broker machine's LAN IP

```powershell
ipconfig
```

Look for **IPv4 Address** on your Wi‑Fi adapter, then set it in the app:

```dart
// lib/config/mqtt_config.dart
static const String brokerHost = '<YOUR_MQTT_BROKER_IP>';
static const int brokerPort = 1883;
```

---

## Step 5 — Install Python test tools (PC)

One-time setup for publishing test messages without `mosquitto_pub`:

```powershell
pip install paho-mqtt
```

Update the broker host in test scripts if needed (`scripts/test_mqtt.py`, `scripts/publish_to_user.py`).

---

## Step 6 — Test MQTT from PC

### Quick connectivity test

```powershell
cd <project-root>
python scripts\test_mqtt.py
```

**Success output:**

```
Port 1883 on <YOUR_MQTT_BROKER_IP>: REACHABLE
Result: CORRECT — MQTT broker is up and accepting connections.
```

### Send a test notification to an employee

```powershell
python scripts\publish_to_user.py <EMPLOYEE_ID>
```

With custom message:

```powershell
python scripts\publish_to_user.py <EMPLOYEE_ID> --title "Issue Assigned" --message "New issue assigned to you" --issue-id ISS-0001
```

### Optional: mosquitto_pub (if Mosquitto CLI is in PATH)

```powershell
mosquitto_pub -h <YOUR_MQTT_BROKER_IP> -p 1883 -t user/<EMPLOYEE_ID> -m "{\"title\":\"Issue Assigned\",\"message\":\"Test message\",\"issue_id\":\"ISS-0001\"}"
```

---

## Step 7 — Network requirements for phones

If the MQTT broker runs on a **local machine**, the Android app must reach it over the **same Wi‑Fi / LAN**.

| Requirement | Details |
|-------------|---------|
| Same Wi‑Fi | Phone and broker host must share the same local network |
| Not mobile data | Cellular data cannot reach private LAN addresses |
| ERPNext vs MQTT | ERPNext (cloud URL) works on any network; a LAN MQTT broker does not |

**Check phone IP:** Settings → Wi‑Fi → your network → IP should be on the same subnet as the broker.

---

## Step 8 — Configure the Flutter app

Set your values in these files (do not commit real credentials or production URLs to public repos):

| File | Setting |
|------|---------|
| `lib/config/mqtt_config.dart` | `brokerHost`, `brokerPort` |
| `lib/config/frappe_config.dart` | `baseUrl` (ERPNext site URL) |

Topic format (automatic after login):

```
user/{employee_id}
```

Run the app:

```powershell
flutter pub get
flutter run
```

---

## Step 9 — Test end-to-end on two phones

1. **Phone A** — login as **User A** → subscribes to `user/{employee_id_A}`
2. **Phone B** — login as **User B** → subscribes to `user/{employee_id_B}`
3. Confirm both show: `Connected — subscribed to user/...`
4. From PC: `python scripts\publish_to_user.py <employee_id_B>`
5. **Only Phone B** should get the notification
6. Or on Phone A: use **Send Notification** → enter Phone B's employee ID

---

## MQTT troubleshooting

| Problem | Cause | Fix |
|---------|-------|-----|
| `NOT sending ping - not connected` | Connection dropped or never established | Tap **Reconnect MQTT**; restart Mosquitto; ensure same Wi‑Fi |
| `Connection failed` / timeout | Phone not on LAN, wrong broker host, or firewall | Check Wi‑Fi, `mqtt_config.dart`, firewall rule |
| Broker only on `127.0.0.1` | Missing `listener 1883` | Add to `mosquitto.conf`, restart service |
| Many `CLOSE_WAIT` in netstat | Stale connections from reconnect loops | `Restart-Service Mosquitto`, hot restart app |
| ERPNext login works, MQTT fails | ERPNext is remote; MQTT broker is local | Phone must join the same network as the broker |
| `mosquitto_pub` not recognized | CLI not in PATH | Use `python scripts\publish_to_user.py` instead |

### View MQTT logs on the phone

```powershell
adb logcat | findstr /i "MQTT CONNECTED MQTT ERROR"
```

### Clear stuck Mosquitto connections

```powershell
Restart-Service Mosquitto
```

---

## Optional — MQTT on the same server as ERPNext

To receive notifications **outside your local Wi‑Fi**, run Mosquitto on your ERPNext/cloud server:

1. Install Mosquitto on that server
2. Configure `listener 1883` and `allow_anonymous true` (or use TLS + auth for production)
3. Open port **1883** in your cloud **Security Group / firewall** (inbound TCP 1883)
4. Update `lib/config/mqtt_config.dart` with the server's public host
5. Update ERPNext `site_config.json`:

   ```json
   {
     "mqtt_broker_host": "<YOUR_MQTT_BROKER_HOST>",
     "mqtt_broker_port": 1883
   }
   ```

---

# ERPNext setup

Set your site URL in `lib/config/frappe_config.dart`.

On each **Employee** record in ERPNext, set **User ID** to the Frappe login email for that person. The **Employee ID** (document name, e.g. `HR-EMP-00001`) is used as the MQTT topic suffix.

Without **User ID**, the app shows: *"No Employee linked to user"*.

---

# ERPNext server hook (auto-publish on issue assign)

When an issue is assigned in ERPNext, publish to `user/{employee_id}` automatically.

1. Copy `frappe/mqtt_notifier.py` into your custom Frappe app
2. Add the hook from `frappe/hooks_example.py`
3. On bench:

   ```bash
   bench pip install paho-mqtt
   ```

4. In `site_config.json`:

   ```json
   {
     "mqtt_broker_host": "<YOUR_MQTT_BROKER_HOST>",
     "mqtt_broker_port": 1883
   }
   ```

Example publish when an issue is assigned:

- **Topic:** `user/{employee_id}`
- **Payload:**

  ```json
  {
    "title": "Issue Assigned",
    "message": "New issue assigned to you",
    "issue_id": "ISS-0001"
  }
  ```

---

# Flutter app — test screen

After login, the test screen shows:

- Employee ID
- MQTT connection status
- Subscribed topic (`user/{employee_id}`)
- Last received notification (saved locally)
- **Start Service** / **Stop Service**
- **Reconnect MQTT**
- **Send Notification** — publish to another employee's topic

---

# Project layout

```
lib/
  config/
    mqtt_config.dart          # Broker host/port and topic helper
    frappe_config.dart        # ERPNext site URL
  services/
    background_service_handler.dart  # MQTT in foreground service
    app_background_service.dart
    frappe_auth_service.dart
    mqtt_publisher.dart         # Send test notifications
    session_storage.dart
  screens/
    login_screen.dart
    test_screen.dart
scripts/
  install_mosquitto_config.ps1  # Add listener 1883 to mosquitto.conf
  mosquitto_push_noti.conf      # Config snippet
  publish_to_user.py            # Test publish to user/{id}
  test_mqtt.py                  # Broker connectivity check
frappe/
  mqtt_notifier.py              # ERPNext Issue assign hook
  hooks_example.py
```

## Configuration checklist

- [ ] Mosquitto installed and running as a Windows service
- [ ] `listener 1883` and `allow_anonymous true` in `mosquitto.conf`
- [ ] Firewall allows inbound TCP 1883
- [ ] `brokerHost` set in `lib/config/mqtt_config.dart`
- [ ] `baseUrl` set in `lib/config/frappe_config.dart`
- [ ] Employee **User ID** linked in ERPNext for each user
- [ ] Phone on same network as broker (if broker is on LAN)
