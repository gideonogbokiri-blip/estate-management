/// Native apps keep using their own secure storage.
String? sharedAccessToken() => null;
String? sharedRefreshToken() => null;
void saveSharedSession({required String accessToken, required String refreshToken}) {}
void clearSharedSession() {}
