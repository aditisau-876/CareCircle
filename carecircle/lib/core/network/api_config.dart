class ApiConfig {
  ApiConfig._();

  // Override at build time with:
  // flutter run --dart-define=CARECIRCLE_API_URL=http://YOUR_PC_LAN_IP:8000
  // Android emulator default: http://10.0.2.2:8000
  // Physical phone: use the PC's Wi-Fi IPv4 address.
  static const String baseUrl = String.fromEnvironment(
    'CARECIRCLE_API_URL',
    defaultValue: 'http://192.168.56.1:8000',
  );

  static const String registerPath = '/api/auth/register';
  static const String loginPath = '/api/auth/login';
  static const String mePath = '/api/auth/me';

  static const String recipientsPath = '/api/profiles/recipients';
  static const String helperProfilePath = '/api/helper/profile';
}
