/// `httpGetText`: downloads a small text reply over HTTPS.
library;

export 'http_text_io.dart' if (dart.library.js_interop) 'http_text_web.dart';
