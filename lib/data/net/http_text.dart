import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

/// Downloads a small text reply over HTTPS. Refuses large or failed replies.
Future<String> httpGetText(Uri uri, {int maxBytes = 256 * 1024}) async {
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
  try {
    return await () async {
      final request = await client.getUrl(uri);
      final response = await request.close();
      if (response.statusCode != 200) {
        throw HttpException('HTTP ${response.statusCode}');
      }
      final bytes = BytesBuilder(copy: false);
      await for (final chunk in response) {
        bytes.add(chunk);
        if (bytes.length > maxBytes) {
          throw const HttpException('Reply too large');
        }
      }
      return utf8.decode(bytes.takeBytes());
    }().timeout(const Duration(seconds: 15));
  } finally {
    client.close(force: true);
  }
}
