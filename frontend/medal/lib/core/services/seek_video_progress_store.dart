// lib/core/services/seek_video_progress_store.dart
// Remembers which SEEK course videos the signed-in user has watched to the end,
// so a chapter keeps its watched videos when it is closed and opened again.
// Video ids look like "yt:<youtube id>" or "canva:<design id>".

import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'api_service.dart';

class SeekVideoProgressStore {
  SeekVideoProgressStore._();
  static final SeekVideoProgressStore instance = SeekVideoProgressStore._();

  Set<String> _watched = {};
  String? _loadedForUser;

  String get _userKey => (ApiService().currentUserId ?? 'anonymous').toString();
  String _prefsKey(String user) => 'seek_videos_watched_$user';

  Future<void> _ensureLoaded() async {
    final user = _userKey;
    if (_loadedForUser == user) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_prefsKey(user));
      _watched = raw == null
          ? {}
          : (jsonDecode(raw) as List).map((e) => e.toString()).toSet();
    } catch (_) {
      _watched = {};
    }
    _loadedForUser = user;
  }

  Future<Set<String>> watchedVideos() async {
    await _ensureLoaded();
    return {..._watched};
  }

  Future<void> markWatched(String videoId) async {
    await _ensureLoaded();
    if (!_watched.add(videoId)) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefsKey(_userKey), jsonEncode(_watched.toList()));
    } catch (_) {}
  }

  /// Forget cached state (used on logout / in tests).
  void reset() {
    _watched = {};
    _loadedForUser = null;
  }
}
