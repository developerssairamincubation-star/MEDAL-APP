// lib/core/seek/seek_chapter_viewer_screen.dart
// Shows one SEEK chapter (its page on framerspace.com) inside the app and only
// lets it be marked complete once every video in it has been watched.
// Chapters without videos (the surveys) unlock when scrolled to the end.
//
// Used by every portal: open it with [SeekChapterViewerScreen.open]; it resolves
// to true when the user taps "Mark chapter complete".

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../services/seek_video_progress_store.dart';
import 'seek_canva_player_screen.dart';
import 'seek_page_scripts.dart';

class SeekChapterVideo {
  final String id;
  final String kind; // youtube | canva
  final bool done;
  final double pct;

  const SeekChapterVideo({
    required this.id,
    required this.kind,
    required this.done,
    required this.pct,
  });

  factory SeekChapterVideo.fromJson(Map<String, dynamic> j) => SeekChapterVideo(
    id: j['id'].toString(),
    kind: (j['kind'] ?? '').toString(),
    done: j['done'] == true,
    pct: (j['pct'] as num?)?.toDouble() ?? 0,
  );
}

/// What the bottom bar of the viewer offers, worked out from the page state.
class SeekChapterGate {
  final bool ready;
  final List<SeekChapterVideo> videos;
  final bool scrolledToEnd;

  const SeekChapterGate({
    required this.ready,
    required this.videos,
    required this.scrolledToEnd,
  });

  int get watched => videos.where((v) => v.done).length;
  bool get hasVideos => videos.isNotEmpty;

  /// A chapter can be completed once its page has loaded and either every video
  /// is watched or, for a chapter with no videos, the page was read to the end.
  bool get canComplete =>
      ready && (hasVideos ? watched == videos.length : scrolledToEnd);

  String get message {
    if (!ready) return 'Loading the chapter…';
    if (!hasVideos) {
      return scrolledToEnd
          ? 'You reached the end of this chapter.'
          : 'Read to the end of the chapter to finish it.';
    }
    if (canComplete) return 'All videos watched.';
    return 'Videos watched: $watched of ${videos.length}. Watch every video to finish this chapter.';
  }
}

class SeekChapterViewerScreen extends StatefulWidget {
  final String title;
  final String url;
  final bool alreadyCompleted;

  const SeekChapterViewerScreen({
    super.key,
    required this.title,
    required this.url,
    this.alreadyCompleted = false,
  });

  /// Opens a chapter. Resolves to true if the user marked it complete.
  static Future<bool> open(
    BuildContext context, {
    required String title,
    required String url,
    bool alreadyCompleted = false,
  }) async {
    final result = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => SeekChapterViewerScreen(
          title: title,
          url: url,
          alreadyCompleted: alreadyCompleted,
        ),
      ),
    );
    return result == true;
  }

  @override
  State<SeekChapterViewerScreen> createState() =>
      _SeekChapterViewerScreenState();
}

class _SeekChapterViewerScreenState extends State<SeekChapterViewerScreen> {
  static const Color _blue = Color(0xFF0467B6);
  static const Color _navy = Color(0xFF111C2D);

  late final WebViewController _controller;
  final Set<String> _watched = {};
  List<SeekChapterVideo> _videos = const [];
  bool _contentReady = false;
  bool _settled = false;
  bool _scrolledToEnd = false;
  bool _loading = true;
  String? _error;
  DateTime _lastChange = DateTime.now();

  SeekChapterGate get _gate => SeekChapterGate(
    ready: _contentReady && _settled,
    videos: _videos,
    scrolledToEnd: _scrolledToEnd,
  );

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Colors.white)
      ..addJavaScriptChannel('MedalBridge', onMessageReceived: _onMessage)
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageStarted: (_) {
            if (mounted) setState(() => _loading = true);
          },
          onPageFinished: (_) {
            if (mounted) setState(() => _loading = false);
            _inject();
          },
          onWebResourceError: (err) {
            if (err.isForMainFrame == true && mounted) {
              setState(
                () => _error =
                    'Could not load this chapter. Check your internet connection.',
              );
            }
          },
          onNavigationRequest: _onNavigation,
        ),
      );
    _start();
  }

  Future<void> _start() async {
    _watched.addAll(await SeekVideoProgressStore.instance.watchedVideos());
    await _controller.loadRequest(Uri.parse(widget.url));
  }

  Future<void> _inject() async {
    try {
      await _controller.runJavaScript(seekChapterPageScript(_watched));
    } catch (_) {}
  }

  /// Keeps the viewer on the course: other framerspace pages are blocked and
  /// links to other sites open in the browser.
  NavigationDecision _onNavigation(NavigationRequest req) {
    if (!req.isMainFrame) return NavigationDecision.navigate;
    final uri = Uri.tryParse(req.url);
    if (uri == null) return NavigationDecision.prevent;
    if (req.url == widget.url) return NavigationDecision.navigate;
    final host = uri.host.toLowerCase();
    if (host.endsWith('framerspace.com')) {
      // Redirects of this same chapter page are fine; other pages are not.
      final segments = Uri.parse(
        widget.url,
      ).pathSegments.where((s) => s.isNotEmpty);
      final chapter = segments.isEmpty ? null : segments.last;
      return chapter != null && uri.pathSegments.contains(chapter)
          ? NavigationDecision.navigate
          : NavigationDecision.prevent;
    }
    if (uri.scheme == 'http' || uri.scheme == 'https') {
      launchUrl(uri, mode: LaunchMode.externalApplication);
    }
    return NavigationDecision.prevent;
  }

  void _onMessage(JavaScriptMessage msg) {
    Map<String, dynamic> data;
    try {
      data = jsonDecode(msg.message) as Map<String, dynamic>;
    } catch (_) {
      return;
    }
    switch (data['type']) {
      case 'videos':
        final videos = ((data['videos'] as List?) ?? const [])
            .map(
              (v) => SeekChapterVideo.fromJson(
                Map<String, dynamic>.from(v as Map),
              ),
            )
            .toList();
        final ready = data['ready'] == true;
        final changed =
            videos.length != _videos.length || ready != _contentReady;
        if (!mounted) return;
        setState(() {
          _videos = videos;
          _contentReady = ready;
          if (changed) {
            _settled = false;
            _lastChange = DateTime.now();
          }
        });
        if (changed) _settleLater();
        break;
      case 'done':
        final id = data['id']?.toString();
        if (id != null && _watched.add(id)) {
          SeekVideoProgressStore.instance.markWatched(id);
        }
        break;
      case 'openCanva':
        _openCanva(data['id'].toString(), data['url'].toString());
        break;
      case 'scrolledEnd':
        if (mounted) setState(() => _scrolledToEnd = true);
        break;
    }
  }

  /// The page builds its content in steps; the chapter only counts as loaded
  /// once its list of videos has stopped changing for two seconds.
  void _settleLater() {
    Future.delayed(const Duration(seconds: 2), () {
      if (!mounted) return;
      if (DateTime.now().difference(_lastChange) >=
          const Duration(milliseconds: 1900)) {
        setState(() => _settled = true);
      }
    });
  }

  Future<void> _openCanva(String id, String url) async {
    final index = _videos
        .where((v) => v.kind == 'canva')
        .toList()
        .indexWhere((v) => v.id == id);
    final pct = await SeekCanvaPlayerScreen.open(
      context,
      url: url,
      title: index >= 0 ? 'Video ${index + 1}' : 'Video',
    );
    final done = pct >= kSeekWatchedThreshold;
    if (done && _watched.add(id)) {
      await SeekVideoProgressStore.instance.markWatched(id);
    }
    try {
      await _controller.runJavaScript(
        'window.__medal && window.__medal.canvaProgress(${jsonEncode(id)}, $pct, $done);',
      );
    } catch (_) {}
  }

  Future<void> _reload() async {
    setState(() {
      _error = null;
      _videos = const [];
      _contentReady = false;
      _settled = false;
      _scrolledToEnd = false;
    });
    await _controller.loadRequest(Uri.parse(widget.url));
  }

  @override
  Widget build(BuildContext context) {
    final gate = _gate;
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        elevation: 0.5,
        leading: IconButton(
          key: const Key('seek_chapter_back'),
          icon: const Icon(
            Icons.arrow_back_ios_new_rounded,
            size: 20,
            color: _navy,
          ),
          onPressed: () => Navigator.of(context).pop(false),
        ),
        title: Text(
          widget.title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: GoogleFonts.inter(
            fontSize: 15,
            fontWeight: FontWeight.w800,
            color: _navy,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Reload',
            icon: const Icon(Icons.refresh_rounded, color: _navy),
            onPressed: _reload,
          ),
        ],
      ),
      body: Stack(
        children: [
          WebViewWidget(controller: _controller),
          if (_loading)
            const LinearProgressIndicator(minHeight: 2, color: _blue),
          if (_error != null)
            Container(
              color: Colors.white,
              alignment: Alignment.center,
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.wifi_off_rounded,
                    size: 40,
                    color: Color(0xFF94A3B8),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    _error!,
                    textAlign: TextAlign.center,
                    style: GoogleFonts.inter(fontSize: 13),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton(
                    onPressed: _reload,
                    child: const Text('Try again'),
                  ),
                ],
              ),
            ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            border: Border(top: BorderSide(color: Color(0xFFE2E8F0))),
          ),
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (gate.ready && gate.hasVideos) ...[
                ClipRRect(
                  borderRadius: BorderRadius.circular(3),
                  child: LinearProgressIndicator(
                    value: gate.watched / gate.videos.length,
                    minHeight: 5,
                    backgroundColor: const Color(0xFFE2EDF8),
                    valueColor: AlwaysStoppedAnimation<Color>(
                      gate.canComplete ? const Color(0xFF16A34A) : _blue,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
              ],
              Text(
                widget.alreadyCompleted
                    ? 'You have completed this chapter.'
                    : gate.message,
                key: const Key('seek_chapter_status'),
                style: GoogleFonts.inter(
                  fontSize: 12,
                  color: const Color(0xFF475569),
                ),
              ),
              const SizedBox(height: 8),
              FilledButton.icon(
                key: const Key('seek_chapter_complete'),
                onPressed: widget.alreadyCompleted || !gate.canComplete
                    ? null
                    : () => Navigator.of(context).pop(true),
                icon: Icon(
                  widget.alreadyCompleted
                      ? Icons.check_circle_rounded
                      : Icons.task_alt_rounded,
                  size: 18,
                ),
                label: Text(
                  widget.alreadyCompleted
                      ? 'Completed'
                      : 'Mark chapter complete',
                ),
                style: FilledButton.styleFrom(
                  backgroundColor: _blue,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
