// Shared wording for status messages and errors. Keep status bar text short and
// use an ellipsis while work is in progress. Error messages should explain what
// happened and what the user can do next. Keep exception details in the logs.

class AppMessages {
  AppMessages._();

  static const String noInternet = 'No internet connection';
  static const String slowInternet = 'Slow internet connection';
  static const String deviceNoData = 'Device not responding – no data received';
  static const String deviceDisconnected = 'Device disconnected';
  static const String bleReconnecting =
      'Bluetooth connection lost – reconnecting…';
  static const String bleDisconnected = 'Bluetooth disconnected';
  static const String gatewayQuiet = 'Gateway not responding';
  static const String sensorsSilent = 'Sensors not reporting';

  static const String disconnected = 'Disconnected';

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

  static const String enterEmailFirst = 'Enter your email address first.';
  static const String invalidEmail = 'Enter a valid email address.';
  static const String resetFailed =
      'Could not send the reset email. Try again.';
}
