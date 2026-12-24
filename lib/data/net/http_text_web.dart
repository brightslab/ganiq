import 'dart:js_interop';

@JS('fetch')
external JSPromise<_Response> _fetch(String url, _Options options);

extension type _Options._(JSObject _) implements JSObject {
  external factory _Options({String credentials, String referrerPolicy});
}

extension type _Response._(JSObject _) implements JSObject {
  external bool get ok;
  external int get status;
  external JSPromise<JSString> text();
}

/// Downloads a small text reply over HTTPS. Refuses large or failed replies.
Future<String> httpGetText(Uri uri, {int maxBytes = 256 * 1024}) async {
  try {
    final reply = await _fetch(
      '$uri',
      _Options(credentials: 'omit', referrerPolicy: 'no-referrer'),
    ).toDart.timeout(const Duration(seconds: 30));
    if (!reply.ok) throw Exception('HTTP ${reply.status}');
    final text = (await reply.text().toDart).toDart;
    if (text.length > maxBytes) throw Exception('Reply too large');
    return text;
  } on Exception {
    rethrow;
  } on Object catch (e) {
    throw Exception('$e'); // JavaScript errors are not Dart exceptions.
  }
}
