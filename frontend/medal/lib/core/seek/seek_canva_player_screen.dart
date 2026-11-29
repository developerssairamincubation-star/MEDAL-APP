// lib/core/seek/seek_canva_player_screen.dart
// Plays one Canva video from the SEEK course full screen and measures how much
// of it was watched. Pops with the watched share (0..1).

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:webview_flutter/webview_flutter.dart';

import 'seek_page_scripts.dart';

class SeekCanvaPlayerScreen extends StatefulWidget {
  final String url;
  final String title;

  const SeekCanvaPlayerScreen({
    super.key,
    required this.url,
    this.title = 'Video',
  });

  /// Opens the player; resolves to the share of the video watched (0..1).
  static Future<double> open(
    BuildContext context, {
    required String url,
    String title = 'Video',
  }) async {
    final result = await Navigator.of(context).push<double>(
      MaterialPageRoute(
        builder: (_) => SeekCanvaPlayerScreen(url: url, title: title),
      ),
    );
    return result ?? 0;
  }

  @override
  State<SeekCanvaPlayerScreen> createState() => _SeekCanvaPlayerScreenState();
}

class _SeekCanvaPlayerScreenState extends State<SeekCanvaPlayerScreen> {
  late final WebViewController _controller;
  double _pct = 0;
  int _position = 0;
  int _duration = 0;
  bool _loading = true;

  bool get _done => _pct >= kSeekWatchedThreshold;

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(const Color(0xFF111111))
      ..addJavaScriptChannel('MedalBridge', onMessageReceived: _onMessage)
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageFinished: (_) {
            if (mounted) setState(() => _loading = false);
            _controller.runJavaScript(seekCanvaPlayerScript);
          },
          // Stay on the video: links inside the player (e.g. "open in Canva") are ignored.
          onNavigationRequest: (req) =>
              !req.isMainFrame ||
                  req.url == widget.url ||
                  req.url.startsWith('about:')
              ? NavigationDecision.navigate
              : NavigationDecision.prevent,
        ),
      )
      ..loadRequest(Uri.parse(widget.url));
  }

  void _onMessage(JavaScriptMessage msg) {
    try {
      final data = jsonDecode(msg.message) as Map<String, dynamic>;
      final pct = (data['pct'] as num?)?.toDouble() ?? 0;
      if (!mounted) return;
      setState(() {
        _pct = pct > _pct ? pct : _pct;
        _position = (data['t'] as num?)?.toInt() ?? _position;
        _duration = (data['dur'] as num?)?.toInt() ?? _duration;
      });
    } catch (_) {}
  }

  String _clock(int s) => '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.of(context).pop(_pct);
      },
      child: Scaffold(
        backgroundColor: const Color(0xFF111111),
        appBar: AppBar(
          backgroundColor: const Color(0xFF111111),
          foregroundColor: Colors.white,
          leading: IconButton(
            key: const Key('seek_canva_close'),
            icon: const Icon(Icons.close_rounded),
            onPressed: () => Navigator.of(context).pop(_pct),
          ),
          title: Text(
            widget.title,
            style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w700),
          ),
        ),
        body: Stack(
          children: [
            WebViewWidget(controller: _controller),
            if (_loading) const LinearProgressIndicator(minHeight: 2),
          ],
        ),
        bottomNavigationBar: SafeArea(
          child: Container(
            color: const Color(0xFF1B1B1B),
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _done
                            ? 'Watched. You can go back to the chapter.'
                            : _duration == 0
                            ? 'Press play to start the video.'
                            : 'Watched ${(_pct * 100).round()}%  •  ${_clock(_position)} / ${_clock(_duration)}',
                        style: GoogleFonts.inter(
                          fontSize: 12.5,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 6),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(3),
                        child: LinearProgressIndicator(
                          value: _pct,
                          minHeight: 5,
                          backgroundColor: Colors.white24,
                          valueColor: AlwaysStoppedAnimation<Color>(
                            _done
                                ? const Color(0xFF22C55E)
                                : const Color(0xFF3B9DF0),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (_done) ...[
                  const SizedBox(width: 12),
                  FilledButton(
                    key: const Key('seek_canva_done'),
                    onPressed: () => Navigator.of(context).pop(_pct),
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF16A34A),
                    ),
                    child: const Text('Done'),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
