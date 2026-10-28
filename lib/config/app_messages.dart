// lib/config/app_messages.dart
//
// Single source of truth for user-facing status and error wording.
// Every screen, provider and the status bar read their text from here, so the
// same problem always reads the same way.
//
// Style rules
//  - Status bar text: short fragment, no full stop. " – " separates the cause,
//    "…" means work is in progress.
//  - Banners, snackbars and dialogs: full sentences end with a full stop.
//    Plain confirmations may be fragments ("Name updated").
//  - Say what happened, then what to do: "Check X and try again."
//  - No "Please". No raw exception text ($e, plugin messages) shown to users.

class AppMessages {
  AppMessages._();

  // ---- Status bar (connection_status_overlay.dart) ---------------------
  static const String noInternet = 'No internet connection';
  static const String slowInternet = 'Slow internet connection';
  static const String deviceNoData = 'Device not responding – no data received';
  static const String deviceDisconnected = 'Device disconnected';
  static const String bleReconnecting =
      'Bluetooth connection lost – reconnecting…';
  static const String bleDisconnected = 'Bluetooth disconnected';
  static const String gatewayQuiet = 'Gateway not responding';
  static const String sensorsSilent = 'Sensors not reporting';

  // ---- Confirmations ---------------------------------------------------
  static const String disconnected = 'Disconnected';

  // ---- Errors / warnings (sentences) ------------------------------------
  static const String generic = 'Something went wrong. Try again.';
  static const String noInternetRetry =
      'No internet connection. Check it and try again.';
  static const String serverUnreachable =
      'Could not reach the server. Check your connection and try again.';
  static const String offlineSavedData =
      'No internet connection. Showing saved data.';
  static const String settingsNotSent =
      'Not connected. Changes are saved on this phone only and are not sent to the pump.';
  static const String notIrrigaugeQr = 'Not an Irrigauge device QR code.';

  static String historyStale(String ago) =>
      'No new data for $ago. Check the gateway and sensor node.';

  // ---- Auth ---------------------------------------------------------------
  static const String enterEmailFirst = 'Enter your email address first.';
  static const String invalidEmail = 'Enter a valid email address.';
  static const String resetFailed =
      'Could not send the reset email. Try again.';
}
