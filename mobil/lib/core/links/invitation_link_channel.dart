import 'dart:async';

import 'package:flutter/services.dart';

/// Android intent link adapter. No URL is logged or persisted.
class InvitationLinkChannel {
  static const MethodChannel _method =
      MethodChannel('com.flowtiger.flowtiger/app_links');
  static const EventChannel _events =
      EventChannel('com.flowtiger.flowtiger/app_links/events');

  Future<Uri?> initialUri() async {
    try {
      final String? value = await _method.invokeMethod<String>('initialLink');
      return parseInvitationUri(value);
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  Stream<Uri> get uriStream => _events
      .receiveBroadcastStream()
      .where((Object? value) => value is String)
      .map((Object? value) => parseInvitationUri(value as String))
      .where((Uri? uri) => uri != null)
      .cast<Uri>();

  static Uri? parseInvitationUri(String? value) {
    if (value == null || value.length > 4096) return null;
    final Uri? uri = Uri.tryParse(value);
    if (uri == null ||
        uri.scheme != 'https' ||
        uri.port != 443 ||
        uri.host.toLowerCase() != 'flowt.gemnative.com' ||
        uri.path != '/invitations/accept' ||
        uri.userInfo.isNotEmpty ||
        uri.fragment.isNotEmpty) {
      return null;
    }
    final List<String> tokens = uri.queryParametersAll['token'] ?? const [];
    if (tokens.length != 1 ||
        tokens.single.isEmpty ||
        tokens.single.length > 512) {
      return null;
    }
    return uri;
  }
}
