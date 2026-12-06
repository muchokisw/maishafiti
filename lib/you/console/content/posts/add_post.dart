import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:image_picker/image_picker.dart';
import 'package:file_picker/file_picker.dart';
import '../../../../services/notification_service.dart';
import '../../../../services/theme_notifier.dart';

class AddPostPage extends StatefulWidget {
  final Map<dynamic, dynamic>? post;

  const AddPostPage({super.key, this.post});

  @override
  State<AddPostPage> createState() => _AddPostPageState();
}

class _AddPostPageState extends State<AddPostPage> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _authorController = TextEditingController();
  final _tagsController = TextEditingController();
  late QuillController
  _contentQuillController; // For Blog Text or Podcast Description

  String _selectedContentType = 'blog';
  bool _isSaving = false;
  XFile? _coverImage;
  PlatformFile? _audioFile;
  String? _existingThumbnailUrl;
  String? _existingContentUrl;

  final List<Map<String, String>> _contentTypes = [
    {'label': 'Blog', 'value': 'blog'},
    {'label': 'Podcast', 'value': 'podcast'},
  ];

  @override
  void initState() {
    super.initState();
    _contentQuillController = QuillController.basic();
    if (widget.post != null) {
      _titleController.text = widget.post!['title']?.toString() ?? '';
      _authorController.text = widget.post!['author']?.toString() ?? '';
      final existingContent = widget.post!['content']?.toString() ?? '';
      if (existingContent.isNotEmpty) {
        _contentQuillController = _parseToController(existingContent);
      }
      _selectedContentType = widget.post!['type']?.toString() ?? 'blog';
      _existingThumbnailUrl = widget.post!['thumbnailUrl']?.toString();
      _existingContentUrl = widget.post!['contentUrl']?.toString();
      final tags = widget.post!['tags'];
      if (tags is List) {
        _tagsController.text = tags.join(', ');
      }
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _authorController.dispose();
    _tagsController.dispose();
    _contentQuillController.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    final picker = ImagePicker();
    final pickedFile = await picker.pickImage(source: ImageSource.gallery);
    if (pickedFile != null) {
      setState(() {
        _coverImage = pickedFile;
      });
    }
  }

  Future<void> _pickAudio() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.audio,
      allowMultiple: false,
    );
    if (result != null && result.files.isNotEmpty) {
      setState(() {
        _audioFile = result.files.first;
      });
    }
  }

  Future<void> _savePost() async {
    if (!_formKey.currentState!.validate()) return;

    if (_coverImage == null && _existingThumbnailUrl == null) {
      NotificationService.showTopFlushbar('Please upload a cover image');
      return;
    }

    if (_selectedContentType == 'podcast' &&
        _audioFile == null &&
        _existingContentUrl == null) {
      NotificationService.showTopFlushbar(
        'Please upload an audio file for the podcast',
      );
      return;
    }

    setState(() => _isSaving = true);

    try {
      if (!mounted) return;

      String finalThumbnailUrl = _existingThumbnailUrl ?? '';
      String finalContentUrl = _existingContentUrl ?? '';
      final contentText = _contentQuillController.document.toPlainText().trim();
      if (contentText.isEmpty) {
        setState(() => _isSaving = false);
        if (mounted) {
          NotificationService.showTopFlushbar('Please enter content');
        }
        return;
      }
      String finalContent = jsonEncode(
        _contentQuillController.document.toDelta().toJson(),
      );

      // Upload Cover Image if selected
      if (_coverImage != null) {
        final storageRef = FirebaseStorage.instance.ref().child(
          'posts_thumbnails/${DateTime.now().millisecondsSinceEpoch}.jpg',
        );

        final uploadTask = await storageRef.putData(
          await _coverImage!.readAsBytes(),
        );
        finalThumbnailUrl = await uploadTask.ref.getDownloadURL();
      }

      // Upload Audio if selected
      if (_selectedContentType == 'podcast' && _audioFile != null) {
        final storageRef = FirebaseStorage.instance.ref().child(
          'posts_audio/${DateTime.now().millisecondsSinceEpoch}_${_audioFile!.name}',
        );

        UploadTask uploadTask;
        if (kIsWeb) {
          uploadTask = storageRef.putData(_audioFile!.bytes!);
        } else {
          uploadTask = storageRef.putFile(File(_audioFile!.path!));
        }

        final snapshot = await uploadTask;
        finalContentUrl = await snapshot.ref.getDownloadURL();
      }

      final postsRef = FirebaseFirestore.instance.collection('posts');

      final String tagsText = _tagsController.text.trim();
      List<String> tagsList =
          tagsText.isNotEmpty
              ? tagsText.split(',').map((e) => e.trim()).toList()
              : [];

      final Map<String, dynamic> postData = {
        'title': _titleController.text.trim(),
        'type': _selectedContentType,
        'author': _authorController.text.trim(),
        'thumbnailUrl': finalThumbnailUrl,
        'content': finalContent,
        'contentUrl': finalContentUrl,
        'tags': tagsList,
        'timestamp': FieldValue.serverTimestamp(),
        'isActive': true,
      };

      if (widget.post != null) {
        await postsRef.doc(widget.post!['id'].toString()).update(postData);
      } else {
        await postsRef.add(postData);
      }

      if (mounted) {
        Navigator.of(context).pop();
        NotificationService.showTopFlushbar('Post saved successfully');
      }
    } catch (e) {
      if (mounted) {
        NotificationService.showTopFlushbar('Error saving post: $e');
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  QuillController _parseToController(String content) {
    try {
      final decoded = jsonDecode(content);
      if (decoded is List) {
        return QuillController(
          document: Document.fromJson(decoded),
          selection: const TextSelection.collapsed(offset: 0),
        );
      }
    } catch (_) {}
    // Fallback: treat as plain text
    final doc = Document();
    doc.insert(0, content);
    return QuillController(
      document: doc,
      selection: const TextSelection.collapsed(offset: 0),
    );
  }

  Widget _buildQuillEditor(
    QuillController controller,
    bool isLight,
    Color themeColor, {
    String placeholder = '',
    double height = 200,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: isLight ? Colors.grey[100] : Colors.grey[900],
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.withOpacity(0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          QuillSimpleToolbar(
            controller: controller,
            config: const QuillSimpleToolbarConfig(
              showBoldButton: true,
              showItalicButton: true,
              showUnderLineButton: true,
              showListBullets: true,
              showListNumbers: true,
              showListCheck: false,
              showDividers: false,
              showFontFamily: false,
              showFontSize: false,
              showSmallButton: false,
              showStrikeThrough: false,
              showInlineCode: false,
              showColorButton: false,
              showBackgroundColorButton: false,
              showClearFormat: false,
              showAlignmentButtons: false,
              showLeftAlignment: false,
              showCenterAlignment: false,
              showRightAlignment: false,
              showJustifyAlignment: false,
              showHeaderStyle: false,
              showCodeBlock: false,
              showQuote: false,
              showIndent: false,
              showLink: false,
              showUndo: false,
              showRedo: false,
              showDirection: false,
              showSearchButton: false,
              showSubscript: false,
              showSuperscript: false,
              showLineHeightButton: false,
            ),
          ),
          Divider(height: 1, color: Colors.grey.withOpacity(0.3)),
          SizedBox(
            height: height,
            child: QuillEditor.basic(
              controller: controller,
              config: QuillEditorConfig(
                placeholder: placeholder,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFieldLabel(String label, Color themeColor) {
    return Text(
      label,
      style: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w600,
        color: themeColor.withOpacity(0.8),
      ),
    );
  }

  InputDecoration _getGoogleFormDecoration(
    bool isLight,
    Color themeColor, {
    String? hint,
  }) {
    return InputDecoration(
      hintText: hint,
      filled: true,
      fillColor: isLight ? Colors.grey[100] : Colors.grey[900],
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: Colors.grey.withOpacity(0.3)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: themeColor, width: 2),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Colors.red, width: 1),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Colors.red, width: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isLight = Theme.of(context).brightness == Brightness.light;
    final themeColor = isLight ? Colors.teal[900]! : Colors.teal[100]!;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios),
          onPressed: () => Navigator.of(context).pop(),
        ),
        toolbarHeight: 72,
        actions: [
          ValueListenableBuilder<ThemeMode>(
            valueListenable: ThemeNotifier.themeMode,
            builder: (context, mode, _) {
              final currentIsLight =
                  mode == ThemeMode.light ||
                  (mode == ThemeMode.system &&
                      MediaQuery.of(context).platformBrightness ==
                          Brightness.light);
              final Color actionColor =
                  currentIsLight ? Colors.teal[900]! : Colors.teal[100]!;
              return IconButton(
                icon: Icon(
                  currentIsLight ? Icons.brightness_4 : Icons.brightness_6,
                  color: actionColor,
                ),
                onPressed: () => ThemeNotifier.toggleTheme(),
              );
            },
          ),
          const SizedBox(width: 16),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 32),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                widget.post == null ? 'Add Post' : 'Edit Post',
                style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: themeColor,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Enter post details below',
                style: TextStyle(color: Colors.grey[600], fontSize: 16),
              ),
              const SizedBox(height: 48),

              _buildFieldLabel('Title', themeColor),
              const SizedBox(height: 12),
              TextFormField(
                controller: _titleController,
                decoration: _getGoogleFormDecoration(
                  isLight,
                  themeColor,
                  hint: 'e.g. 5 Tips for a Healthy Heart',
                ),
                validator:
                    (value) =>
                        value == null || value.isEmpty ? 'Required' : null,
              ),
              const SizedBox(height: 32),

              _buildFieldLabel('Content Type', themeColor),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value: _selectedContentType,
                decoration: _getGoogleFormDecoration(isLight, themeColor),
                items:
                    _contentTypes.map((typeMap) {
                      return DropdownMenuItem<String>(
                        value: typeMap['value']!,
                        child: Text(typeMap['label']!),
                      );
                    }).toList(),
                onChanged: (newValue) {
                  setState(() {
                    _selectedContentType = newValue!;
                    _contentQuillController.dispose();
                    _contentQuillController = QuillController.basic();
                  });
                },
              ),
              const SizedBox(height: 32),

              _buildFieldLabel('Author', themeColor),
              const SizedBox(height: 12),
              TextFormField(
                controller: _authorController,
                decoration: _getGoogleFormDecoration(
                  isLight,
                  themeColor,
                  hint: 'e.g. Jubilee Wellness Team',
                ),
                validator:
                    (value) =>
                        value == null || value.isEmpty ? 'Required' : null,
              ),
              const SizedBox(height: 32),

              _buildFieldLabel('Cover Image', themeColor),
              const SizedBox(height: 12),
              InkWell(
                onTap: _pickImage,
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  height: 150,
                  decoration: BoxDecoration(
                    color: isLight ? Colors.grey[100] : Colors.grey[900],
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.grey.withOpacity(0.3)),
                    image:
                        _coverImage != null || _existingThumbnailUrl != null
                            ? DecorationImage(
                              image:
                                  _coverImage != null
                                      ? (kIsWeb
                                          ? NetworkImage(_coverImage!.path)
                                              as ImageProvider
                                          : FileImage(File(_coverImage!.path)))
                                      : NetworkImage(_existingThumbnailUrl!)
                                          as ImageProvider,
                              fit: BoxFit.cover,
                            )
                            : null,
                  ),
                  child:
                      _coverImage == null && _existingThumbnailUrl == null
                          ? Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.add_photo_alternate,
                                size: 40,
                                color: Colors.grey[500],
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'Tap to upload cover image',
                                style: TextStyle(color: Colors.grey[500]),
                              ),
                            ],
                          )
                          : null,
                ),
              ),
              const SizedBox(height: 32),

              if (_selectedContentType == 'podcast') ...[
                _buildFieldLabel('Audio File', themeColor),
                const SizedBox(height: 12),
                InkWell(
                  onTap: _pickAudio,
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    height: 120,
                    decoration: BoxDecoration(
                      color: isLight ? Colors.grey[100] : Colors.grey[900],
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.grey.withOpacity(0.3)),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          _audioFile == null && _existingContentUrl == null
                              ? Icons.audiotrack
                              : Icons.check_circle,
                          size: 40,
                          color:
                              _audioFile == null && _existingContentUrl == null
                                  ? Colors.grey[500]
                                  : Colors.teal,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          _audioFile == null
                              ? (_existingContentUrl == null
                                  ? 'Tap to upload audio'
                                  : 'Audio uploaded (Tap to change)')
                              : 'Audio selected: ${_audioFile!.name}',
                          style: TextStyle(
                            color: Colors.grey[500],
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 32),
              ],

              _buildFieldLabel('Tags (Comma-Separated)', themeColor),
              const SizedBox(height: 12),
              TextFormField(
                controller: _tagsController,
                decoration: _getGoogleFormDecoration(
                  isLight,
                  themeColor,
                  hint: 'Heart, Health, Wellness',
                ),
              ),
              const SizedBox(height: 32),

              _buildFieldLabel(
                _selectedContentType == 'blog' ? 'Content' : 'Description',
                themeColor,
              ),
              const SizedBox(height: 12),
              _buildQuillEditor(
                _contentQuillController,
                isLight,
                themeColor,
                placeholder:
                    _selectedContentType == 'blog'
                        ? 'Write your post...'
                        : 'Enter description...',
                height: _selectedContentType == 'blog' ? 240.0 : 160.0,
              ),
              const SizedBox(height: 48),

              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _isSaving ? null : _savePost,
                  style: FilledButton.styleFrom(
                    backgroundColor: themeColor,
                    foregroundColor: isLight ? Colors.white : Colors.black,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 20),
                  ),
                  child:
                      _isSaving
                          ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                          : const Text(
                            'Save',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                ),
              ),
              const SizedBox(height: 48),
            ],
          ),
        ),
      ),
    );
  }
}
