import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../domain/weather.dart';
import '../l10n/ru.dart';

const cloud = bool.fromEnvironment('CLOUD');

class Conflict implements Exception {}

class Disk {
  static const vault = FlutterSecureStorage();
  static const key = 'skyletter.disk.v1';
  static final uri = Uri.https('webdav.yandex.ru', '/Nebo-cities-v1.json');
  static Future<List<String>?> credentials() async {
    final raw = await vault.read(key: key);
    return raw == null ? null : List<String>.from(jsonDecode(raw));
  }

  static Future<List<City>> merge(
    http.Client client,
    List<City> local,
    String user,
    String pass,
  ) async {
    if (user.isEmpty || user.contains(':') || pass.isEmpty) {
      throw const FormatException();
    }
    final auth = 'Basic ${base64Encode(utf8.encode('$user:$pass'))}';
    Future<http.Response> send(
      String method, {
      String? content,
      String? tag,
    }) async {
      final request = http.Request(method, uri)
        ..followRedirects = false
        ..headers['Authorization'] = auth;
      if (content != null) {
        request.headers['Content-Type'] = 'application/json; charset=utf-8';
        if (tag == null) {
          request.headers['If-None-Match'] = '*';
        } else {
          request.headers['If-Match'] = tag;
        }
        request.body = content;
      }
      final response = await client.send(request);
      if ((response.contentLength ?? 0) > 512000) throw Conflict();
      return http.Response.fromStream(response);
    }

    final res = await send('GET').timeout(const Duration(seconds: 15));
    final items = <String, City>{
      for (final c in local)
        if (c.name != Ru.location) c.id: c,
    };
    String? tag;
    final remote = <String>{};
    if (res.statusCode == 200) {
      tag = res.headers['etag'];
      try {
        final json = jsonDecode(utf8.decode(res.bodyBytes));
        if (json['format'] != 'skyletter-1') throw Conflict();
        for (final row in json['cities']) {
          final c = City.from(row);
          if (c.name.isEmpty ||
              c.name.length > 150 ||
              c.name == Ru.location ||
              c.lat.abs() > 90 ||
              c.lon.abs() > 180) {
            throw Conflict();
          }
          remote.add(c.id);
          items.putIfAbsent(c.id, () => c);
        }
      } catch (_) {
        throw Conflict();
      }
    } else if (res.statusCode != 404) {
      throw const FormatException();
    }
    if (res.statusCode == 404 || items.keys.any((id) => !remote.contains(id))) {
      if (res.statusCode == 200 && tag == null) throw Conflict();
      final body = jsonEncode({
        'format': 'skyletter-1',
        'cities': items.values.map((c) => c.json).toList(),
      });
      final result = await send(
        'PUT',
        content: body,
        tag: tag,
      ).timeout(const Duration(seconds: 15));
      if (result.statusCode == 412) throw Conflict();
      if (![200, 201, 204].contains(result.statusCode)) {
        throw const FormatException();
      }
    }
    return [
      ...local,
      ...items.values.where((c) => !local.any((e) => e.id == c.id)),
    ];
  }
}
