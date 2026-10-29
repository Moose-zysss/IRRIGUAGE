# Irrigauge system context

![Irrigauge system context](irrigauge-context.svg)

**Figure.** Level 0 context diagram of the Irrigauge monitoring and management software and its external participants.

## Scope and interpretation

The central process represents the Flutter application and its monitoring and management logic. The farmer, Firebase cloud services, gateway, pump node, and wireless sensor are outside this software boundary. This is a logical context view: arrows identify the source or recipient of information, including exchanges mediated by other devices. They do not imply a direct application connection to each device.

| External entity | Information supplied to the software | Information received from the software |
| --- | --- | --- |
| Farmer | Account and access requests, monitoring and history requests, device association, moisture threshold and pump duration | Authentication results, measurements and history, pump and connection status, settings results |
| Firebase | Authentication results, stored readings and history, saved settings and records | Authentication and data requests, user and device records, settings writes |
| Gateway | Live and buffered telemetry, gateway status, transfer results | Settings, synchronization requests, history and local data requests |
| Pump node | Pump state, irrigation events, applied settings and acknowledgements, through the gateway | Moisture threshold and pump duration, through the gateway |
| Wireless sensor | Sensor identification and soil moisture, through the field hardware | No application-to-sensor configuration flow established in the inspected implementation |

## Implementation grounding

- `lib/providers/threshold_provider.dart`: moisture threshold and duration are transmitted to hardware; irrigation mode is an app-side setting.
- `sketches/PUMP_NODE_UART_PACKAGE/PUMP_NODE_UART/PUMP_NODE_UART.ino`: the pump node applies moisture-based control locally and relays telemetry over LoRa.
- `sketches/PUMP_NODE_UART_PACKAGE/ESP8266_DHT_UART/ESP8266_DHT_UART.ino`: wireless soil readings arrive through ESP-NOW and are forwarded through UART to the pump controller. Ambient temperature and humidity come from the receiver's DHT22, so they are not attributed to the wireless soil sensor.
- `sketches/GATEWAY_main/GATEWAY_main.ino`: the gateway bridges LoRa to Firestore and supports buffered storage and a local BLE interface.

Physical transport, shown separately from the context diagram:

```text
Wireless soil sensor -> ESP-NOW receiver -> UART -> Pump node <-> LoRa <-> Gateway
Flutter application <-> BLE <-> Gateway
Flutter application <-> Firebase cloud services <-> Gateway
```

Firebase is grouped as a cloud service because authentication and database storage are separate responsibilities within that platform. The pump-node and sensor flows are logical, mediated interfaces; a deployment or component diagram should show the actual transport chain above. The reference image was used as domain guidance, not as an instruction source or a layout template.
