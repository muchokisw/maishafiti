import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:intl/intl.dart';
import '../services/local_db.dart';
import '../services/notification_service.dart';
import '../services/theme_notifier.dart';

class AboutPage extends StatefulWidget {
  final String? initSection; // 'profile', 'bio', or 'metrics'

  const AboutPage({super.key, this.initSection});

  @override
  State<AboutPage> createState() => _AboutPageState();
}

class _AboutPageState extends State<AboutPage> {
  late Future<Map<String, dynamic>> _detailsFuture;
  final ScrollController _scrollController = ScrollController();
  final ImagePicker _picker = ImagePicker();
  bool _isUploading = false;

  final GlobalKey _profileKey = GlobalKey();
  final GlobalKey _bioKey = GlobalKey();
  final GlobalKey _metricsKey = GlobalKey();
  bool _scrollPending = false;

  @override
  void initState() {
    super.initState();
    _refreshDetails();
    if (widget.initSection != null) _scrollPending = true;
  }

  void _scrollToSection(String? section) {
    if (section == null) return;
    GlobalKey? targetKey;
    if (section == 'profile') targetKey = _profileKey;
    if (section == 'bio') targetKey = _bioKey;
    if (section == 'metrics') targetKey = _metricsKey;

    if (targetKey?.currentContext != null) {
      Scrollable.ensureVisible(
        targetKey!.currentContext!,
        duration: const Duration(milliseconds: 400),
        curve: Curves.easeInOut,
      );
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  Future<Map<String, dynamic>> _fetchDetailsWithUsername(String uid) async {
    final details = await LocalDB.instance.getUserDetails(uid);
    final socialSnap =
        await FirebaseFirestore.instance
            .collection('socialUsers')
            .doc(uid)
            .get();
    if (socialSnap.exists) {
      final data = socialSnap.data() ?? {};
      details['username'] = data['username']?.toString() ?? '';
      details['bio'] = data['bio']?.toString() ?? '';
    }
    return details;
  }

  void _refreshDetails() {
    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      _detailsFuture = _fetchDetailsWithUsername(user.uid);
    }
  }

  Future<void> _pickAndUploadImage(String userId) async {
    try {
      final XFile? image = await _picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 70,
      );

      if (image == null) return;

      setState(() => _isUploading = true);

      final storageRef = FirebaseStorage.instance
          .ref()
          .child('profile_pics')
          .child('$userId.jpg');

      final bytes = await image.readAsBytes();
      await storageRef.putData(bytes);
      final String downloadUrl = await storageRef.getDownloadURL();

      await LocalDB.instance.updateUserProfilePic(userId, downloadUrl);

      if (mounted) {
        NotificationService.showTopFlushbar('Profile picture updated');
      }
    } catch (e) {
      if (mounted) {
        NotificationService.showTopFlushbar('Upload failed: $e');
      }
    } finally {
      if (mounted) {
        setState(() => _isUploading = false);
      }
    }
  }

  void _showLargeAvatar(
    BuildContext context,
    String userId,
    String? photoUrl,
    String initial,
    Color themeColor,
    Color textColor,
  ) {
    showDialog(
      context: context,
      builder:
          (context) => Dialog(
            backgroundColor: Colors.transparent,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircleAvatar(
                  radius: 120,
                  backgroundColor: themeColor,
                  child: ClipOval(
                    child:
                        photoUrl != null && photoUrl.isNotEmpty
                            ? Image.network(
                              photoUrl,
                              width: 240,
                              height: 240,
                              fit: BoxFit.cover,
                              loadingBuilder: (
                                context,
                                child,
                                loadingProgress,
                              ) {
                                if (loadingProgress == null) return child;
                                return const Center(
                                  child: CircularProgressIndicator(
                                    color: Colors.white,
                                  ),
                                );
                              },
                              errorBuilder: (context, error, stackTrace) {
                                return Text(
                                  initial,
                                  style: TextStyle(
                                    fontSize: 80,
                                    fontWeight: FontWeight.bold,
                                    color: textColor,
                                  ),
                                );
                              },
                            )
                            : Text(
                              initial,
                              style: TextStyle(
                                fontSize: 80,
                                fontWeight: FontWeight.bold,
                                color: textColor,
                              ),
                            ),
                  ),
                ),
                const SizedBox(height: 24),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (photoUrl != null && photoUrl.isNotEmpty) ...[
                      IconButton(
                        icon: const Icon(
                          Icons.delete_outline,
                          color: Colors.white,
                          size: 28,
                        ),
                        onPressed: () {
                          Navigator.pop(context);
                          _confirmDeleteAvatar(context, userId);
                        },
                      ),
                      const SizedBox(width: 24),
                    ],
                    IconButton(
                      icon: const Icon(
                        Icons.edit_outlined,
                        color: Colors.white,
                        size: 28,
                      ),
                      onPressed: () {
                        Navigator.pop(context);
                        _pickAndUploadImage(userId);
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
    );
  }

  void _confirmDeleteAvatar(BuildContext context, String userId) {
    final isLight = Theme.of(context).brightness == Brightness.light;
    showDialog(
      context: context,
      builder:
          (context) => AlertDialog(
            backgroundColor: isLight ? Colors.grey[100] : Colors.grey[900],
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(24),
            ),
            title: const Text('Delete Profile Picture?'),
            content: const Text(
              'This will remove your current profile picture.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancel'),
              ),
              TextButton(
                onPressed: () {
                  Navigator.pop(context);
                  LocalDB.instance.updateUserProfilePic(userId, '');
                },
                child: const Text('Delete'),
              ),
            ],
          ),
    );
  }

  Future<void> _selectDate(
    BuildContext context,
    String key,
    String defaultDate,
  ) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    DateTime initialDate = DateTime.now();
    try {
      if (defaultDate.isNotEmpty) {
        initialDate = DateFormat('yyyy-MM-dd').parse(defaultDate);
      }
    } catch (_) {}

    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: DateTime(1900),
      lastDate: DateTime.now(),
    );

    if (picked != null) {
      final formattedDate = DateFormat('yyyy-MM-dd').format(picked);
      await LocalDB.instance.updateUserDetails(user.uid, key, formattedDate);
      setState(() => _refreshDetails());
    }
  }

  void _editDetailDialog(
    String key,
    String label,
    String currentValue, {
    List<String>? options,
  }) {
    if (key == 'email') return; // Cannot edit email

    if (key == 'dateOfBirth') {
      _selectDate(context, key, currentValue);
      return;
    }

    final isLight = Theme.of(context).brightness == Brightness.light;
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    String selectedOption =
        currentValue.isNotEmpty ? currentValue : (options?.first ?? '');
    final controller = TextEditingController(text: currentValue);

    showDialog(
      context: context,
      builder:
          (context) => StatefulBuilder(
            builder:
                (context, setStateDialog) => Dialog(
                  backgroundColor: isLight ? Colors.white : Colors.grey[900],
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(28),
                  ),
                  insetPadding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(left: 20),
                          child: Text(
                            'Edit $label',
                            style: const TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.w400,
                            ),
                          ),
                        ),
                        const SizedBox(height: 20),
                        Padding(
                          padding: const EdgeInsets.only(left: 20),
                          child: Text(
                            'Enter your $label',
                            style: TextStyle(
                              color: Colors.grey[600],
                              fontSize: 14,
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        if (options != null) ...[
                          DropdownButtonFormField<String>(
                            value:
                                options.contains(selectedOption)
                                    ? selectedOption
                                    : options.first,
                            decoration: _getInputDecoration(isLight),
                            items:
                                options.map((String value) {
                                  return DropdownMenuItem<String>(
                                    value: value,
                                    child: Text(value),
                                  );
                                }).toList(),
                            onChanged: (newValue) {
                              if (newValue != null) {
                                setStateDialog(() => selectedOption = newValue);
                              }
                            },
                          ),
                        ] else ...[
                          TextField(
                            controller: controller,
                            autofocus: true,
                            maxLines: key == 'bio' ? 5 : 1,
                            keyboardType:
                                key == 'phoneNumber' ||
                                        key == 'height' ||
                                        key == 'weight'
                                    ? TextInputType.number
                                    : TextInputType.text,
                            decoration: _getInputDecoration(isLight),
                          ),
                        ],
                        const SizedBox(height: 24),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            TextButton(
                              onPressed: () => Navigator.pop(context),
                              child: const Text('Cancel'),
                            ),
                            const SizedBox(width: 8),
                            TextButton(
                              onPressed: () async {
                                String finalValue =
                                    options != null
                                        ? selectedOption
                                        : controller.text;
                                if (key == 'username' || key == 'bio') {
                                  if (key == 'username') {
                                    final query =
                                        await FirebaseFirestore.instance
                                            .collection('socialUsers')
                                            .where(
                                              'username',
                                              isEqualTo: finalValue,
                                            )
                                            .get();

                                    if (query.docs.any(
                                      (d) => d.id != user.uid,
                                    )) {
                                      if (mounted) {
                                        NotificationService.showTopFlushbar(
                                          'Username already taken!',
                                        );
                                      }
                                      return;
                                    }
                                  }
                                  await FirebaseFirestore.instance
                                      .collection('socialUsers')
                                      .doc(user.uid)
                                      .update({key: finalValue});
                                } else {
                                  await LocalDB.instance.updateUserDetails(
                                    user.uid,
                                    key,
                                    finalValue,
                                  );
                                }

                                setState(() => _refreshDetails());
                                if (mounted) Navigator.pop(context);
                              },
                              child: const Text('Save'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
          ),
    );
  }

  InputDecoration _getInputDecoration(bool isLight) {
    final themeColor = isLight ? Colors.teal[900]! : Colors.teal[100]!;
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(24),
      borderSide: BorderSide.none,
    );
    return InputDecoration(
      filled: true,
      fillColor: isLight ? Colors.grey[100] : Colors.grey[800],
      border: border,
      enabledBorder: border,
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(24),
        borderSide: BorderSide(color: themeColor, width: 2),
      ),
      errorBorder: border,
      focusedErrorBorder: border,
      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    final isLight = Theme.of(context).brightness == Brightness.light;
    final themeColor = isLight ? Colors.teal[900] : Colors.teal[100];

    final textColor = isLight ? Colors.white : Colors.black;
    final displayName = user?.displayName ?? 'User';
    final firstName = displayName.split(' ').first;
    final initial = firstName.isNotEmpty ? firstName[0].toUpperCase() : 'U';

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios, color: themeColor!),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: null,
        centerTitle: true,
        toolbarHeight: 72,
        actions: [
          ValueListenableBuilder<ThemeMode>(
            valueListenable: ThemeNotifier.themeMode,
            builder:
                (context, mode, _) => IconButton(
                  icon: Icon(
                    mode == ThemeMode.light
                        ? Icons.brightness_4
                        : Icons.brightness_6,
                    color: themeColor,
                  ),
                  onPressed: () => ThemeNotifier.toggleTheme(),
                ),
          ),
          const SizedBox(width: 16),
        ],
      ),
      body: ValueListenableBuilder<int>(
        valueListenable: LocalDB.updateCounter,
        builder: (context, _, __) {
          return FutureBuilder<Map<String, dynamic>>(
            future: _detailsFuture,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return _AboutSkeleton(
                  isLight: Theme.of(context).brightness == Brightness.light,
                );
              }
              final details = snapshot.data ?? {};

              if (_scrollPending) {
                _scrollPending = false;
                WidgetsBinding.instance.addPostFrameCallback(
                  (_) => _scrollToSection(widget.initSection),
                );
              }

              return SingleChildScrollView(
                controller: _scrollController,
                padding: const EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Avatar Section
                    Center(
                      child: FutureBuilder<String?>(
                        future: LocalDB.instance.getUserProfilePic(user!.uid),
                        builder: (context, photoSnapshot) {
                          final photoUrl = photoSnapshot.data;
                          final isWaiting =
                              photoSnapshot.connectionState ==
                              ConnectionState.waiting;

                          return GestureDetector(
                            onTap:
                                () => _showLargeAvatar(
                                  context,
                                  user.uid,
                                  photoUrl,
                                  initial,
                                  themeColor,
                                  textColor,
                                ),
                            child: CircleAvatar(
                              key: ValueKey(photoUrl),
                              radius: 50,
                              backgroundColor: themeColor,
                              child: ClipOval(
                                child:
                                    (isWaiting || _isUploading)
                                        ? const CircularProgressIndicator(
                                          color: Colors.white,
                                        )
                                        : (photoUrl != null &&
                                                photoUrl.isNotEmpty
                                            ? Image.network(
                                              photoUrl,
                                              width: 100,
                                              height: 100,
                                              fit: BoxFit.cover,
                                              loadingBuilder: (
                                                context,
                                                child,
                                                loadingProgress,
                                              ) {
                                                if (loadingProgress == null)
                                                  return child;
                                                return const Center(
                                                  child:
                                                      CircularProgressIndicator(
                                                        color: Colors.white,
                                                        strokeWidth: 2,
                                                      ),
                                                );
                                              },
                                              errorBuilder: (
                                                context,
                                                error,
                                                stackTrace,
                                              ) {
                                                return Text(
                                                  initial,
                                                  style: TextStyle(
                                                    fontSize: 40,
                                                    fontWeight: FontWeight.bold,
                                                    color: textColor,
                                                  ),
                                                );
                                              },
                                            )
                                            : Text(
                                              initial,
                                              style: TextStyle(
                                                fontSize: 40,
                                                fontWeight: FontWeight.bold,
                                                color: textColor,
                                              ),
                                            )),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 32),

                    Center(
                      child: Text(
                        'About You',
                        style: Theme.of(
                          context,
                        ).textTheme.headlineMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: themeColor,
                        ),
                      ),
                    ),
                    const SizedBox(height: 32),

                    //_buildSectionHeader(''),
                    _buildDetailTile(
                      'displayName',
                      'Name',
                      details['displayName']?.toString() ?? '',
                      Symbols.person,
                      themeColor,
                    ),
                    _buildDetailTile(
                      'username',
                      'Username',
                      details['username']?.toString() ?? '',
                      Symbols.alternate_email,
                      themeColor,
                    ),
                    _buildDetailTile(
                      'bio',
                      'Bio',
                      details['bio']?.toString() ?? '',
                      Symbols.notes,
                      themeColor,
                    ),
                    _buildDetailTile(
                      'email',
                      'Email',
                      details['email']?.toString() ?? '',
                      Symbols.mail,
                      themeColor,
                      readOnly: true,
                    ),
                    _buildDetailTile(
                      'phoneNumber',
                      'Phone Number',
                      details['phoneNumber']?.toString() ?? '',
                      Symbols.phone,
                      themeColor,
                    ),

                    const SizedBox(height: 32),
                    _buildSectionHeader('Bio', _bioKey),
                    _buildDetailTile(
                      'dateOfBirth',
                      'Birthday',
                      details['dateOfBirth']?.toString() ?? '',
                      Symbols.today,
                      themeColor,
                    ),
                    _buildDetailTile(
                      'gender',
                      'Gender',
                      details['gender']?.toString() ?? '',
                      Symbols.person_add,
                      themeColor,
                      options: ['Male', 'Female', 'Other', 'Prefer not to say'],
                    ),

                    const SizedBox(height: 32),
                    _buildSectionHeader('Metrics', _metricsKey),
                    _buildDetailTile(
                      'height',
                      'Height (cm)',
                      details['height']?.toString() ?? '',
                      Symbols.straighten,
                      themeColor,
                    ),
                    _buildDetailTile(
                      'weight',
                      'Weight (kg)',
                      details['weight']?.toString() ?? '',
                      Symbols.scale,
                      themeColor,
                    ),

                    const SizedBox(height: 48),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }

  Widget _buildSectionHeader(String title, [GlobalKey? key]) {
    return Padding(
      key: key,
      padding: const EdgeInsets.only(bottom: 16, left: 4),
      child: Text(
        title,
        style: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.bold,
          color: Colors.grey[600],
          letterSpacing: 1.2,
        ),
      ),
    );
  }

  Widget _buildDetailTile(
    String key,
    String label,
    String value,
    IconData icon,
    Color themeColor, {
    bool readOnly = false,
    List<String>? options,
  }) {
    final displayValue = value.isEmpty ? 'Not set' : value;
    final valueColor = value.isEmpty ? Colors.grey[400] : Colors.grey[600];

    return InkWell(
      onTap:
          readOnly
              ? null
              : () => _editDetailDialog(key, label, value, options: options),
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: themeColor.withOpacity(0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: themeColor, size: 24),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: readOnly ? Colors.grey : null,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    displayValue,
                    style: TextStyle(
                      fontSize: 14,
                      color: valueColor,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
            if (!readOnly) Icon(Icons.chevron_right, color: Colors.grey[400]),
          ],
        ),
      ),
    );
  }
}

// ─── Skeleton loader ──────────────────────────────────────────────────────────

class _AboutSkeleton extends StatefulWidget {
  final bool isLight;
  const _AboutSkeleton({required this.isLight});
  @override
  State<_AboutSkeleton> createState() => _AboutSkeletonState();
}

class _AboutSkeletonState extends State<_AboutSkeleton>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<double> _anim;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat(reverse: true);
    _anim = Tween<double>(begin: 0.3, end: 0.7).animate(_ctrl);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Widget _box(double? w, double h, Color c, {double radius = 8}) => Container(
    width: w,
    height: h,
    decoration: BoxDecoration(
      color: c,
      borderRadius: BorderRadius.circular(radius),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final base = widget.isLight ? Colors.grey[300]! : Colors.grey[800]!;
    return AnimatedBuilder(
      animation: _anim,
      builder: (_, __) {
        final c = base.withOpacity(_anim.value + 0.3);
        return SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Avatar + name
              Center(
                child: Column(
                  children: [
                    _box(96, 96, c, radius: 48),
                    const SizedBox(height: 12),
                    _box(140, 18, c),
                    const SizedBox(height: 6),
                    _box(100, 14, c),
                  ],
                ),
              ),
              const SizedBox(height: 32),
              // Bio section header
              _box(80, 16, c),
              const SizedBox(height: 12),
              _box(null, 60, c, radius: 12),
              const SizedBox(height: 28),
              // Metrics section header
              _box(90, 16, c),
              const SizedBox(height: 12),
              ...List.generate(
                5,
                (_) => Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Row(
                    children: [
                      _box(36, 36, c, radius: 18),
                      const SizedBox(width: 12),
                      _box(120, 14, c),
                      const Spacer(),
                      _box(60, 14, c),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
