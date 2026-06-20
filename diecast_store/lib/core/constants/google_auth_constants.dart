class GoogleAuthConstants {
  // Web OAuth client ID from Firebase project, used to request a valid ID token.
  static const String serverClientId = String.fromEnvironment(
    'GOOGLE_SERVER_CLIENT_ID',
    defaultValue:
        '1053962346056-luaaa8t74arguinv5fib9ito6nse7ena.apps.googleusercontent.com',
  );
}
