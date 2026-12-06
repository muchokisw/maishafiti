import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter_quill/flutter_quill.dart';
import '../../../services/theme_notifier.dart';

class PostDetailsPage extends StatefulWidget {
  final Map<dynamic, dynamic> post;

  const PostDetailsPage({super.key, required this.post});

  @override
  State<PostDetailsPage> createState() => _PostDetailsPageState();
}

class _PostDetailsPageState extends State<PostDetailsPage> {
  late AudioPlayer _audioPlayer;
  bool _isPlaying = false;
  Duration _duration = Duration.zero;
  Duration _position = Duration.zero;
  bool _isPodcast = false;
  QuillController? _contentController;

  @override
  void initState() {
    super.initState();
    final String type = widget.post['type']?.toString().toLowerCase() ?? '';
    final String contentUrl =
        widget.post['contentUrl']?.toString().trim() ?? '';

    if (type == 'podcast' && contentUrl.isNotEmpty) {
      _isPodcast = true;
      _audioPlayer = AudioPlayer();

      _audioPlayer.onPlayerStateChanged.listen((state) {
        if (mounted) {
          setState(() {
            _isPlaying = state == PlayerState.playing;
          });
        }
      });

      _audioPlayer.onDurationChanged.listen((newDuration) {
        if (mounted) {
          setState(() {
            _duration = newDuration;
          });
        }
      });

      _audioPlayer.onPositionChanged.listen((newPosition) {
        if (mounted) {
          setState(() {
            _position = newPosition;
          });
        }
      });

      _audioPlayer.setSource(UrlSource(contentUrl));
    }

    final String rawContent = widget.post['content']?.toString() ?? '';
    if (rawContent.isNotEmpty) {
      try {
        final decoded = jsonDecode(rawContent);
        if (decoded is List) {
          _contentController = QuillController(
            document: Document.fromJson(decoded),
            selection: const TextSelection.collapsed(offset: 0),
            readOnly: true,
          );
        }
      } catch (_) {}
      _contentController ??= QuillController(
        document: Document()..insert(0, rawContent),
        selection: const TextSelection.collapsed(offset: 0),
        readOnly: true,
      );
    } else {
      _contentController = QuillController.basic()..readOnly = true;
    }
  }

  @override
  void dispose() {
    if (_isPodcast) {
      _audioPlayer.dispose();
    }
    _contentController?.dispose();
    super.dispose();
  }

  String _formatDuration(Duration d) {
    final h = d.inHours;
    final m = d.inMinutes.remainder(60).toString().padLeft(h > 0 ? 2 : 1, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return h > 0 ? '$h:$m:$s' : '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final isLight = Theme.of(context).brightness == Brightness.light;
    final themeColor = isLight ? Colors.teal[900]! : Colors.teal[100]!;
    final String thumbnailUrl = widget.post['thumbnailUrl']?.toString() ?? '';

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios, color: themeColor),
          onPressed: () => Navigator.of(context).pop(),
        ),
        toolbarHeight: 72,
        actions: [
          ValueListenableBuilder<ThemeMode>(
            valueListenable: ThemeNotifier.themeMode,
            builder: (context, mode, _) {
              return IconButton(
                icon: Icon(
                  mode == ThemeMode.light
                      ? Icons.brightness_4
                      : Icons.brightness_6,
                  color: themeColor,
                ),
                onPressed: () => ThemeNotifier.toggleTheme(),
              );
            },
          ),
          const SizedBox(width: 16),
        ],
      ),
      bottomNavigationBar:
          _isPodcast
              ? SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                  child: Container(
                    decoration: BoxDecoration(
                      color: isLight ? Colors.grey[100] : Colors.grey[900],
                      borderRadius: BorderRadius.circular(24),
                    ),
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              _formatDuration(_position),
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: themeColor,
                              ),
                            ),
                            Text(
                              _duration > Duration.zero
                                  ? _formatDuration(_duration)
                                  : '--:--',
                              style: TextStyle(
                                fontSize: 13,
                                color: Colors.grey[500],
                              ),
                            ),
                          ],
                        ),
                        SliderTheme(
                          data: SliderTheme.of(context).copyWith(
                            trackHeight: 4,
                            thumbShape: const RoundSliderThumbShape(
                              enabledThumbRadius: 6,
                            ),
                            overlayShape: const RoundSliderOverlayShape(
                              overlayRadius: 14,
                            ),
                          ),
                          child: Slider(
                            min: 0,
                            max:
                                _duration.inSeconds > 0
                                    ? _duration.inSeconds.toDouble()
                                    : 1,
                            value:
                                _duration.inSeconds > 0
                                    ? _position.inSeconds.toDouble().clamp(
                                      0,
                                      _duration.inSeconds.toDouble(),
                                    )
                                    : 0,
                            activeColor: themeColor,
                            inactiveColor: themeColor.withOpacity(0.2),
                            onChanged:
                                _duration.inSeconds > 0
                                    ? (v) async => await _audioPlayer.seek(
                                      Duration(seconds: v.toInt()),
                                    )
                                    : null,
                          ),
                        ),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            IconButton(
                              tooltip: 'Back 10s',
                              icon: Icon(
                                Icons.replay_10_rounded,
                                color: themeColor,
                                size: 32,
                              ),
                              onPressed: () async {
                                final n =
                                    _position - const Duration(seconds: 10);
                                await _audioPlayer.seek(
                                  n < Duration.zero ? Duration.zero : n,
                                );
                              },
                            ),
                            const SizedBox(width: 12),
                            SizedBox(
                              width: 56,
                              height: 56,
                              child: FilledButton(
                                onPressed: () async {
                                  if (_isPlaying) {
                                    await _audioPlayer.pause();
                                  } else {
                                    await _audioPlayer.resume();
                                  }
                                },
                                style: FilledButton.styleFrom(
                                  backgroundColor: themeColor,
                                  foregroundColor:
                                      isLight ? Colors.white : Colors.black,
                                  shape: const CircleBorder(),
                                  padding: EdgeInsets.zero,
                                ),
                                child: Icon(
                                  _isPlaying
                                      ? Icons.pause_rounded
                                      : Icons.play_arrow_rounded,
                                  size: 30,
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            IconButton(
                              tooltip: 'Forward 30s',
                              icon: Icon(
                                Icons.forward_30_rounded,
                                color: themeColor,
                                size: 32,
                              ),
                              onPressed: () async {
                                if (_duration > Duration.zero) {
                                  final n =
                                      _position + const Duration(seconds: 30);
                                  await _audioPlayer.seek(
                                    n > _duration ? _duration : n,
                                  );
                                }
                              },
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              )
              : null,
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(24),
                child: Stack(
                  children: [
                    SizedBox(
                      width: double.infinity,
                      height: 250,
                      child:
                          thumbnailUrl.isNotEmpty
                              ? Image.network(
                                thumbnailUrl,
                                width: double.infinity,
                                height: 250,
                                fit: BoxFit.cover,
                              )
                              : Container(
                                color:
                                    isLight
                                        ? Colors.grey[200]
                                        : Colors.grey[800],
                                child: Icon(
                                  Icons.headphones,
                                  size: 64,
                                  color: themeColor.withOpacity(0.4),
                                ),
                              ),
                    ),
                    Positioned.fill(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Colors.transparent,
                              Colors.black.withOpacity(0.75),
                            ],
                            stops: const [0.4, 1.0],
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      bottom: 20,
                      left: 20,
                      right: 20,
                      child: Text(
                        widget.post['title']?.toString() ?? '',
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(24.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 8),
                  if (_contentController != null)
                    QuillEditor.basic(
                      controller: _contentController!,
                      config: const QuillEditorConfig(
                        scrollable: false,
                        padding: EdgeInsets.zero,
                      ),
                    ),
                  const SizedBox(height: 48),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
