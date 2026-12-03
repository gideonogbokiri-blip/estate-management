import 'dart:html' as html;

/// Written by the single sign-in page at /login/ so all Flutter web apps can
/// start with the same session without asking the user to sign in again.
String? sharedAccessToken() => html.window.localStorage['estate_shared_accessToken'];
String? sharedRefreshToken() => html.window.localStorage['estate_shared_refreshToken'];

/// Persists the signed-in session so any remounted client instance can
/// restore it (in-memory fields live only on the current instance).
void saveSharedSession({required String accessToken, required String refreshToken}) {
  html.window.localStorage['estate_shared_accessToken'] = accessToken;
  html.window.localStorage['estate_shared_refreshToken'] = refreshToken;
}

void clearSharedSession() {
  html.window.localStorage.remove('estate_shared_accessToken');
  html.window.localStorage.remove('estate_shared_refreshToken');
}
