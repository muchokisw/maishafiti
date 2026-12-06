import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_generative_ai/google_generative_ai.dart';
import 'package:maishafiti/services/theme_notifier.dart';
import 'package:maishafiti/services/notification_service.dart';
import 'agents/agents_service.dart';

class ChatPage extends StatefulWidget {
  const ChatPage({super.key});

  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> {
  final TextEditingController _msgController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final FocusNode _focusNode = FocusNode();

  late final AgentsCoordinator _agentsCoordinator;
  final List<Content> _chatHistory = [];
  final List<Map<String, dynamic>> _sessions = [];

  bool _isLoading = false;
  bool _isSending = false;
  String? _hoveredSessionId;
  String? _sessionId;
  String _currentTitle = 'New Chat';
  bool _isInitialized = false;

  StreamSubscription? _chatSubscription;

  @override
  void initState() {
    super.initState();
    _focusNode.addListener(() {
      setState(() {});
    });
    _msgController.addListener(() {
      setState(() {});
    });
    _agentsCoordinator = AgentsCoordinator(
      const String.fromEnvironment('GEMINI_API_KEY'),
    );
    _sessionId = DateTime.now().millisecondsSinceEpoch.toString();
    _isInitialized = true;
    _loadSessions();
  }

  Future<void> _loadSessions() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    final colSnap =
        await FirebaseFirestore.instance
            .collection('chats')
            .doc(user.uid)
            .collection('sessions')
            .get();

    if (colSnap.docs.isNotEmpty) {
      final List<Map<String, dynamic>> sessionsList = [];
      for (final doc in colSnap.docs) {
        final d = doc.data();
        sessionsList.add({
          'id': doc.id,
          'title': d['title'] ?? 'New Chat',
          'timestamp': d['timestamp'] ?? 0,
          'isPinned': d['isPinned'] ?? false,
        });
      }

      sessionsList.sort((a, b) {
        final bool aPinned = a['isPinned'] ?? false;
        final bool bPinned = b['isPinned'] ?? false;
        if (aPinned != bPinned) return bPinned ? 1 : -1;
        return (b['timestamp'] as num).compareTo(a['timestamp'] as num);
      });

      if (mounted) {
        setState(() {
          _sessions.clear();
          _sessions.addAll(sessionsList);

          final currentSession = _sessions.firstWhere(
            (s) => s['id'] == _sessionId,
            orElse: () => {},
          );
          if (currentSession.isNotEmpty) {
            _currentTitle = currentSession['title'] ?? 'New Chat';
          }
        });
      }
    }
  }

  void _openSessionsMenu() {
    final isLight = Theme.of(context).brightness == Brightness.light;
    final themeColor = isLight ? Colors.teal[900]! : Colors.teal[100]!;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      isDismissible: true,
      enableDrag: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black26,
      builder: (ctx) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 24),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(28),
            child: Container(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(ctx).size.height * 0.6,
              ),
              decoration: BoxDecoration(
                color: isLight ? Colors.grey[100] : Colors.grey[900],
                borderRadius: BorderRadius.circular(28),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SizedBox(height: 12),
                  Container(
                    width: 40,
                    height: 5,
                    decoration: BoxDecoration(
                      color: Colors.grey[400],
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 4,
                    ),
                    child: Row(
                      children: [
                        const SizedBox(width: 24),
                        Text(
                          'Chats',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: themeColor,
                          ),
                        ),
                        const Spacer(),
                        IconButton(
                          icon: Icon(Icons.add, color: themeColor),
                          onPressed: () {
                            Navigator.pop(ctx);
                            _startNewChat();
                          },
                        ),
                      ],
                    ),
                  ),
                  Flexible(
                    child: ListView.builder(
                      shrinkWrap: true,
                      padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                      itemCount: _sessions.length,
                      itemBuilder: (context, index) {
                        final session = _sessions[index];
                        final bool isCurrent = session['id'] == _sessionId;
                        final bool isPinned = session['isPinned'] ?? false;
                        final Color itemColor =
                            isCurrent
                                ? themeColor
                                : (isLight ? Colors.black : Colors.white);

                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 2),
                          child: MouseRegion(
                            onEnter: (_) {
                              setState(() => _hoveredSessionId = session['id']);
                            },
                            onExit: (_) {
                              if (_hoveredSessionId == session['id']) {
                                setState(() => _hoveredSessionId = null);
                              }
                            },
                            child: Material(
                              color: Colors.transparent,
                              child: Container(
                                decoration: BoxDecoration(
                                  color:
                                      isCurrent
                                          ? themeColor.withOpacity(0.2)
                                          : (_hoveredSessionId == session['id']
                                              ? themeColor.withOpacity(0.12)
                                              : null),
                                  borderRadius: BorderRadius.circular(32),
                                ),
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(32),
                                  onTap: () {
                                    Navigator.pop(ctx);
                                    _loadChat(session['id']);
                                  },
                                  child: Padding(
                                    padding: const EdgeInsets.fromLTRB(
                                      24,
                                      10,
                                      0,
                                      10,
                                    ),
                                    child: Row(
                                      children: [
                                        if (isPinned)
                                          Icon(
                                            Icons.push_pin,
                                            size: 16,
                                            color: itemColor,
                                          ),
                                        if (isPinned) const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            session['title'],
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 16,
                                              fontWeight:
                                                  isCurrent
                                                      ? FontWeight.w600
                                                      : FontWeight.normal,
                                              color: itemColor,
                                            ),
                                          ),
                                        ),
                                        PopupMenuButton<String>(
                                          tooltip: '',
                                          iconColor: itemColor,
                                          color:
                                              isLight
                                                  ? Colors.grey[200]
                                                  : Colors.grey[800],
                                          elevation: 0,
                                          position: PopupMenuPosition.under,
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(
                                              24,
                                            ),
                                          ),
                                          onSelected: (value) {
                                            if (value == 'rename') {
                                              _showRenameDialog(
                                                session['id'],
                                                session['title'],
                                              );
                                            } else if (value == 'pin') {
                                              _togglePin(
                                                session['id'],
                                                isPinned,
                                              );
                                            } else if (value == 'delete') {
                                              _confirmDelete(session['id']);
                                            }
                                          },
                                          itemBuilder:
                                              (context) => [
                                                PopupMenuItem(
                                                  value: 'rename',
                                                  child: const Text('Rename'),
                                                ),
                                                PopupMenuItem(
                                                  value: 'pin',
                                                  child: Text(
                                                    isPinned ? 'Unpin' : 'Pin',
                                                  ),
                                                ),
                                                const PopupMenuDivider(),
                                                PopupMenuItem(
                                                  value: 'delete',
                                                  child: Text(
                                                    'Delete',
                                                    style: TextStyle(
                                                      color: Colors.red[400],
                                                    ),
                                                  ),
                                                ),
                                              ],
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  void _renameSession(String id, String newTitle) {
    if (newTitle.trim().isEmpty) return;
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    FirebaseFirestore.instance
        .collection('chats')
        .doc(user.uid)
        .collection('sessions')
        .doc(id)
        .update({'title': newTitle.trim()});
    _loadSessions();
  }

  void _togglePin(String id, bool currentStatus) {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    FirebaseFirestore.instance
        .collection('chats')
        .doc(user.uid)
        .collection('sessions')
        .doc(id)
        .update({'isPinned': !currentStatus});
    _loadSessions();
  }

  void _confirmDelete(String id) {
    final isLight = Theme.of(context).brightness == Brightness.light;
    showDialog(
      context: context,
      builder:
          (context) => AlertDialog(
            backgroundColor: isLight ? Colors.grey[100] : Colors.grey[900],
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(24),
            ),
            title: const Text('Delete Chat?'),
            content: const Text(
              'This will permanently delete this conversation.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancel'),
              ),
              TextButton(
                onPressed: () {
                  Navigator.pop(context);
                  _deleteSession(id);
                },
                child: const Text('Delete'),
              ),
            ],
          ),
    );
  }

  void _deleteSession(String id) {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    final sessionRef = FirebaseFirestore.instance
        .collection('chats')
        .doc(user.uid)
        .collection('sessions')
        .doc(id);
    sessionRef.collection('messages').get().then((msgs) {
      final batch = FirebaseFirestore.instance.batch();
      for (final doc in msgs.docs) {
        batch.delete(doc.reference);
      }
      batch.delete(sessionRef);
      batch.commit();
    });

    if (_sessionId == id) {
      _startNewChat();
    } else {
      _loadSessions();
    }
  }

  void _showRenameDialog(String id, String currentTitle) {
    final isLight = Theme.of(context).brightness == Brightness.light;
    final controller = TextEditingController(text: currentTitle);
    showDialog(
      context: context,
      builder:
          (context) => AlertDialog(
            backgroundColor: isLight ? Colors.grey[100] : Colors.grey[900],
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(24),
            ),
            insetPadding: const EdgeInsets.symmetric(
              horizontal: 40,
              vertical: 24,
            ),
            title: const Text('Rename Chat'),
            content: SizedBox(
              width: 320,
              child: TextField(
                controller: controller,
                autofocus: true,
                decoration: _getInputDecoration(
                  isLight,
                  hint: 'Enter new title',
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancel'),
              ),
              TextButton(
                onPressed: () {
                  _renameSession(id, controller.text);
                  Navigator.pop(context);
                },
                child: const Text('Rename'),
              ),
            ],
          ),
    );
  }

  InputDecoration _getInputDecoration(bool isLight, {String? hint}) {
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(24),
      borderSide: BorderSide.none,
    );
    return InputDecoration(
      hintText: hint,
      filled: true,
      fillColor: isLight ? Colors.grey[200] : Colors.grey[800],
      border: border,
      enabledBorder: border,
      focusedBorder: border,
      errorBorder: border,
      focusedErrorBorder: border,
      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
    );
  }

  Future<void> _loadChat(String id) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    setState(() {
      _isLoading = true;
      _chatHistory.clear();
      _sessionId = id;
      _currentTitle =
          _sessions.firstWhere(
            (s) => s['id'] == id,
            orElse: () => {},
          )['title'] ??
          'New Chat';
    });

    final colSnap =
        await FirebaseFirestore.instance
            .collection('chats')
            .doc(user.uid)
            .collection('sessions')
            .doc(id)
            .collection('messages')
            .orderBy('timestamp')
            .get();

    if (colSnap.docs.isNotEmpty) {
      final List<Content> history = [];
      for (final doc in colSnap.docs) {
        final msg = doc.data();
        if (msg['user'] != null)
          history.add(Content.text(msg['user'] as String));
        if (msg['model'] != null)
          history.add(Content.model([TextPart(msg['model'] as String)]));
      }

      if (mounted) {
        setState(() {
          _chatHistory.clear();
          _chatHistory.addAll(history);
          _isLoading = false;
        });
        _scrollToBottom();
      }
    } else {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _startNewChat() {
    setState(() {
      _sessionId = DateTime.now().millisecondsSinceEpoch.toString();
      _chatHistory.clear();
      _currentTitle = 'New Chat';
    });
  }

  void _stopProcessing() {
    _chatSubscription?.cancel();
    setState(() {
      _isLoading = false;
      _isSending = false;
    });
  }

  void _sendMessage() async {
    final text = _msgController.text.trim();
    if (text.isEmpty || !_isInitialized || _isSending) return;

    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    setState(() {
      _isSending = true;
      _isLoading = true;
      _chatHistory.add(Content.text(text));
      _msgController.clear();
    });

    _scrollToBottom();

    // Fire title generation in parallel — don't await it before responding.
    if (_chatHistory.length == 1 && _currentTitle == 'New Chat') {
      _agentsCoordinator
          .generateTitle(text)
          .then((title) {
            if (mounted) {
              setState(() => _currentTitle = title);
              _saveTitle(user.uid, title);
            }
          })
          .catchError((_) {});
    }

    // Add a placeholder model entry that we'll update chunk-by-chunk.
    setState(() {
      _chatHistory.add(Content.model([TextPart('')]));
      _isLoading = false;
    });

    final int modelIndex = _chatHistory.length - 1;
    final StringBuffer responseBuffer = StringBuffer();

    try {
      _chatSubscription = _agentsCoordinator
          .processQueryStream(text, _chatHistory.sublist(0, modelIndex))
          .listen(
            (chunk) {
              if (!mounted) return;
              responseBuffer.write(chunk);
              setState(() {
                _chatHistory[modelIndex] = Content.model([
                  TextPart(responseBuffer.toString()),
                ]);
              });
              _scrollToBottom();
            },
            onDone: () {
              if (!mounted) return;
              final fullResponse = responseBuffer.toString();
              setState(() => _isSending = false);
              _saveMessage(user.uid, text, fullResponse);
            },
            onError: (e) {
              if (!mounted) return;
              // Remove the empty placeholder on error.
              setState(() {
                _chatHistory.removeAt(modelIndex);
                _isLoading = false;
                _isSending = false;
              });
              NotificationService.showTopFlushbar(
                'Could not get a response right now. Please try again.',
              );
            },
          );
    } catch (e) {
      setState(() {
        if (modelIndex < _chatHistory.length) {
          _chatHistory.removeAt(modelIndex);
        }
        _isLoading = false;
        _isSending = false;
      });
      NotificationService.showTopFlushbar(
        'Could not get a response right now. Please try again.',
      );
    }
  }

  void _saveTitle(String userId, String title) {
    FirebaseFirestore.instance
        .collection('chats')
        .doc(userId)
        .collection('sessions')
        .doc(_sessionId!)
        .set({
          'title': title,
          'timestamp': DateTime.now().millisecondsSinceEpoch,
          'isPinned': false,
        }, SetOptions(merge: true));
    _loadSessions();
  }

  void _saveMessage(String userId, String userMsg, String modelRsp) {
    final now = DateTime.now().millisecondsSinceEpoch;
    final sessionRef = FirebaseFirestore.instance
        .collection('chats')
        .doc(userId)
        .collection('sessions')
        .doc(_sessionId!);
    Future.wait([
      sessionRef.collection('messages').add({
        'user': userMsg,
        'model': modelRsp,
        'timestamp': now,
      }),
      sessionRef.set({'timestamp': now}, SetOptions(merge: true)),
    ]);
  }

  void _scrollToBottom() {
    Future.delayed(const Duration(milliseconds: 100), () {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  void dispose() {
    _chatSubscription?.cancel();
    _focusNode.dispose();
    _msgController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isLight = Theme.of(context).brightness == Brightness.light;
    final themeColor = isLight ? Colors.teal[900]! : Colors.teal[100]!;
    final toggleColor = isLight ? Colors.teal[900]! : Colors.teal[100]!;
    final bgColor = Theme.of(context).scaffoldBackgroundColor;

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 72,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new),
          onPressed: () => Navigator.pop(context),
        ),
        title: null,
        centerTitle: true,
        actions: [
          ValueListenableBuilder<ThemeMode>(
            valueListenable: ThemeNotifier.themeMode,
            builder: (context, mode, _) {
              return IconButton(
                icon: Icon(
                  mode == ThemeMode.light
                      ? Icons.brightness_4
                      : Icons.brightness_6,
                  color: toggleColor,
                ),
                onPressed: () => ThemeNotifier.toggleTheme(),
              );
            },
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Column(
        children: [
          if (_currentTitle != 'New Chat' && _currentTitle.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
              child: Align(
                alignment: Alignment.center,
                child: Text(
                  _currentTitle,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          Expanded(
            child: Stack(
              children: [
                _chatHistory.isEmpty
                    ? Center(child: _buildEmptyState(isLight, themeColor))
                    : ListView.builder(
                      controller: _scrollController,
                      padding: const EdgeInsets.fromLTRB(20, 20, 20, 40),
                      itemCount: _chatHistory.length,
                      itemBuilder: (context, index) {
                        final content = _chatHistory[index];
                        return _buildMessageItem(content, isLight, themeColor);
                      },
                    ),
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  child: IgnorePointer(
                    child: Container(
                      height: 40,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            bgColor,
                            bgColor.withOpacity(0.8),
                            bgColor.withOpacity(0.0),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  bottom: 0,
                  left: 0,
                  right: 0,
                  child: IgnorePointer(
                    child: Container(
                      height: 40,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            bgColor.withOpacity(0.0),
                            bgColor.withOpacity(0.8),
                            bgColor,
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (_isLoading)
            const Padding(
              padding: EdgeInsets.only(bottom: 8),
              child: Center(
                child: SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
            ),
          _buildInputBar(isLight, themeColor),
          _buildFineprint(isLight),
        ],
      ),
    );
  }

  Widget _buildEmptyState(bool isLight, Color themeColor) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.auto_awesome, size: 48, color: themeColor),
        const SizedBox(height: 24),
        Text(
          'How can MaishaFiti help?',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: isLight ? Colors.black87 : Colors.white70,
          ),
        ),
      ],
    );
  }

  Widget _buildMessageItem(Content content, bool isLight, Color themeColor) {
    final isUser = content.role == 'user';
    final text = (content.parts.first as TextPart).text;

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
      child: Column(
        crossAxisAlignment:
            isUser ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        children: [
          if (!isUser)
            Padding(
              padding: const EdgeInsets.only(bottom: 8, left: 4),
              child: Icon(Icons.auto_awesome, color: themeColor, size: 20),
            ),
          Row(
            mainAxisAlignment:
                isUser ? MainAxisAlignment.end : MainAxisAlignment.start,
            children: [
              Flexible(
                child: Container(
                  padding:
                      isUser
                          ? const EdgeInsets.symmetric(
                            vertical: 12,
                            horizontal: 16,
                          )
                          : EdgeInsets.zero,
                  decoration: BoxDecoration(
                    color:
                        isUser
                            ? (isLight ? Colors.grey[200]! : Colors.grey[800]!)
                            : Colors.transparent,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: _buildRichText(text, isUser, isLight),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildRichText(String text, bool isUser, bool isLight) {
    final textColor = isLight ? Colors.grey[900]! : Colors.grey[100]!;
    final lines = text.split('\n');
    final widgets = <Widget>[];

    for (int i = 0; i < lines.length; i++) {
      final line = lines[i];
      final trimmed = line.trim();

      // --- or ___ → Divider
      if (trimmed == '---' || trimmed == '___') {
        widgets.add(
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Divider(color: textColor, thickness: 1, height: 1),
          ),
        );
        continue;
      }

      // ### Heading
      if (trimmed.startsWith('### ')) {
        widgets.add(
          Padding(
            padding: EdgeInsets.only(top: i > 0 ? 4 : 0),
            child: Text(
              trimmed.substring(4),
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 16,
                color: textColor,
                height: 1.5,
              ),
            ),
          ),
        );
        continue;
      }

      // * Bullet — indent wrapped lines to align with text after bullet
      if (trimmed.startsWith('* ')) {
        final bulletContent = trimmed.substring(2);
        widgets.add(
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 1),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '• ',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                    color: textColor,
                    height: 1.5,
                  ),
                ),
                Expanded(child: _buildInlineRich(bulletContent, textColor)),
              ],
            ),
          ),
        );
        continue;
      }

      // Plain line (may contain **bold**)
      widgets.add(_buildInlineRich(trimmed, textColor));
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: widgets,
    );
  }

  Widget _buildInlineRich(String text, Color textColor) {
    return RichText(
      text: TextSpan(
        style: TextStyle(
          color: textColor,
          fontFamily: 'Futura',
          fontSize: 15,
          height: 1.5,
        ),
        children: _parseBold(text, textColor),
      ),
    );
  }

  List<TextSpan> _parseBold(String text, Color color) {
    final List<TextSpan> spans = [];
    final regExp = RegExp(r'\*\*(.*?)\*\*');
    int start = 0;
    for (final match in regExp.allMatches(text)) {
      if (match.start > start)
        spans.add(TextSpan(text: text.substring(start, match.start)));
      spans.add(
        TextSpan(
          text: match.group(1),
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
      );
      start = match.end;
    }
    if (start < text.length) spans.add(TextSpan(text: text.substring(start)));
    return spans;
  }

  Widget _buildInputBar(bool isLight, Color themeColor) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      child: SafeArea(
        top: false,
        child: Container(
          decoration: BoxDecoration(
            color: isLight ? Colors.grey[100] : Colors.grey[900],
            borderRadius: BorderRadius.circular(24),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: _msgController,
                focusNode: _focusNode,
                style: const TextStyle(fontSize: 15),
                maxLines: 5,
                minLines: 1,
                decoration: const InputDecoration(
                  hintText: 'Ask MaishaFiti',
                  hintStyle: TextStyle(color: Colors.grey, fontSize: 15),
                  border: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  errorBorder: InputBorder.none,
                  disabledBorder: InputBorder.none,
                  contentPadding: EdgeInsets.fromLTRB(20, 16, 20, 8),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
                child: Row(
                  children: [
                    IconButton(
                      icon: Icon(Icons.menu, color: themeColor),
                      onPressed: () {
                        _focusNode.unfocus();
                        _openSessionsMenu();
                      },
                    ),
                    const Spacer(),
                    _isLoading || _isSending
                        ? IconButton(
                          icon: const Icon(Icons.stop_circle_rounded, size: 28),
                          color: themeColor,
                          onPressed: _stopProcessing,
                        )
                        : _msgController.text.isNotEmpty
                        ? IconButton(
                          icon: Icon(
                            Icons.arrow_circle_up_rounded,
                            color: themeColor,
                            size: 28,
                          ),
                          onPressed: _sendMessage,
                        )
                        : const SizedBox.shrink(),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFineprint(bool isLight) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
      alignment: Alignment.center,
      child: Text(
        'MaishaFiti Assist is AI and can make mistakes, so double-check important information. Always consult a human expert for critical health decisions.',
        style: TextStyle(
          fontSize: 11,
          color: isLight ? Colors.grey[500] : Colors.grey[600],
        ),
      ),
    );
  }
}
