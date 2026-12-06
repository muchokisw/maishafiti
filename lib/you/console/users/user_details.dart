import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import '../../../services/local_db.dart';
import '../../../services/theme_notifier.dart';

class UserDetailsPage extends StatefulWidget {
  final String userId;
  const UserDetailsPage({super.key, required this.userId});

  @override
  State<UserDetailsPage> createState() => _UserDetailsPageState();
}

class _UserDetailsPageState extends State<UserDetailsPage> {
  Map<String, dynamic> _details = {};
  bool _loading = true;
  bool _toggling = false;
  bool _isActive = true;
  bool _rrActive = false;
  bool _rrToggling = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final details = await LocalDB.instance.getUserDetails(widget.userId);

    // Fetch username / bio from socialUsers
    final socialSnap =
        await FirebaseFirestore.instance
            .collection('socialUsers')
            .doc(widget.userId)
            .get();
    if (socialSnap.exists) {
      final data = socialSnap.data() ?? {};
      details['username'] = data['username']?.toString() ?? '';
      details['bio'] = data['bio']?.toString() ?? '';
    }

    // Fetch isActive and role from users in Firestore
    final userDoc =
        await FirebaseFirestore.instance
            .collection('users')
            .doc(widget.userId)
            .get();
    final isActive = userDoc.data()?['isActive'] != false;
    final role = userDoc.data()?['role']?.toString() ?? '';

    // Fetch round robin active status
    final rrSnap =
        await FirebaseFirestore.instance
            .collection('roundRobin')
            .doc(widget.userId)
            .get();
    final rrActive = rrSnap.data()?['active'] == true;

    if (mounted) {
      setState(() {
        _details = details;
        _isActive = isActive;
        _details['role'] = role;
        _rrActive = rrActive;
        _loading = false;
      });
    }
  }

  Future<void> _toggleActive() async {
    final newValue = !_isActive;
    final label = newValue ? 'activate' : 'deactivate';

    final confirmed = await showDialog<bool>(
      context: context,
      builder:
          (ctx) => AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(24),
            ),
            title: Text('${label[0].toUpperCase()}${label.substring(1)} user?'),
            content: Text('Are you sure you want to $label this account?'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: Text(label[0].toUpperCase() + label.substring(1)),
              ),
            ],
          ),
    );
    if (confirmed != true) return;

    setState(() => _toggling = true);
    await FirebaseFirestore.instance
        .collection('users')
        .doc(widget.userId)
        .update({'isActive': newValue});
    if (mounted)
      setState(() {
        _isActive = newValue;
        _toggling = false;
      });
  }

  Future<void> _toggleRoundRobin(bool newValue) async {
    setState(() => _rrToggling = true);
    await FirebaseFirestore.instance
        .collection('roundRobin')
        .doc(widget.userId)
        .set({'active': newValue}, SetOptions(merge: true));
    if (mounted)
      setState(() {
        _rrActive = newValue;
        _rrToggling = false;
      });
  }

  @override
  Widget build(BuildContext context) {
    final isLight = Theme.of(context).brightness == Brightness.light;
    final themeColor = isLight ? Colors.teal[900]! : Colors.teal[100]!;
    final textOnTheme = isLight ? Colors.white : Colors.black;

    final name = (_details['displayName'] ?? 'User').toString();
    final photo = (_details['profilePicUrl'] ?? '').toString();
    final initial = name.isNotEmpty ? name[0].toUpperCase() : '?';

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios, color: themeColor),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: null,
        centerTitle: true,
        toolbarHeight: 72,
        backgroundColor: Colors.transparent,
        elevation: 0,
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
      body:
          _loading
              ? Center(child: CircularProgressIndicator(color: themeColor))
              : SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Avatar
                    Center(
                      child: CircleAvatar(
                        radius: 50,
                        backgroundColor: themeColor,
                        backgroundImage:
                            photo.isNotEmpty ? NetworkImage(photo) : null,
                        child:
                            photo.isEmpty
                                ? Text(
                                  initial,
                                  style: TextStyle(
                                    fontSize: 40,
                                    fontWeight: FontWeight.bold,
                                    color: textOnTheme,
                                  ),
                                )
                                : null,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Center(
                      child: Text(
                        name,
                        style: Theme.of(
                          context,
                        ).textTheme.headlineMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: themeColor,
                        ),
                      ),
                    ),
                    const SizedBox(height: 32),

                    _tile(
                      'Name',
                      _details['displayName'],
                      Symbols.person,
                      themeColor,
                    ),
                    _tile(
                      'Username',
                      _details['username'],
                      Symbols.alternate_email,
                      themeColor,
                    ),
                    _editableTile(
                      'Role',
                      _details['role'],
                      Symbols.admin_panel_settings,
                      themeColor,
                    ),
                    if (_details['role'] == 'support') ...[
                      const SizedBox(height: 8),
                      _sectionHeader('Round Robin'),
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: 4,
                          horizontal: 4,
                        ),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: themeColor.withOpacity(0.1),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Icon(
                                Icons.support_agent,
                                color: themeColor,
                                size: 24,
                              ),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Receive support requests',
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    _rrActive
                                        ? 'Active in rotation'
                                        : 'Inactive',
                                    style: TextStyle(
                                      fontSize: 14,
                                      color:
                                          _rrActive
                                              ? themeColor
                                              : Colors.grey[400],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            _rrToggling
                                ? SizedBox(
                                  width: 24,
                                  height: 24,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: themeColor,
                                  ),
                                )
                                : Switch(
                                  value: _rrActive,
                                  activeColor: themeColor,
                                  onChanged: _toggleRoundRobin,
                                ),
                          ],
                        ),
                      ),
                    ],
                    _tile('Bio', _details['bio'], Symbols.notes, themeColor),
                    _tile('Email', _details['email'], Symbols.mail, themeColor),
                    _tile(
                      'Phone',
                      _details['phoneNumber'],
                      Symbols.phone,
                      themeColor,
                    ),

                    const SizedBox(height: 32),
                    _sectionHeader('Bio'),
                    _tile(
                      'Birthday',
                      _details['dateOfBirth'],
                      Symbols.today,
                      themeColor,
                    ),
                    _tile(
                      'Gender',
                      _details['gender'],
                      Symbols.person_add,
                      themeColor,
                    ),

                    const SizedBox(height: 32),
                    _sectionHeader('Metrics'),
                    _tile(
                      'Height (cm)',
                      _details['height'],
                      Symbols.straighten,
                      themeColor,
                    ),
                    _tile(
                      'Weight (kg)',
                      _details['weight'],
                      Symbols.scale,
                      themeColor,
                    ),

                    const SizedBox(height: 48),
                    // Deactivate / Activate button
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor:
                              _isActive ? Colors.red[700] : themeColor,
                          minimumSize: const Size.fromHeight(56),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(24),
                          ),
                        ),
                        onPressed: _toggling ? null : _toggleActive,
                        child:
                            _toggling
                                ? SizedBox(
                                  height: 20,
                                  width: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: textOnTheme,
                                  ),
                                )
                                : Text(
                                  _isActive
                                      ? 'Deactivate Account'
                                      : 'Activate Account',
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                      ),
                    ),
                    const SizedBox(height: 32),
                  ],
                ),
              ),
    );
  }

  Widget _sectionHeader(String title) {
    return Padding(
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

  Widget _tile(String label, dynamic value, IconData icon, Color themeColor) {
    final display =
        (value == null || value.toString().isEmpty)
            ? 'Not set'
            : value.toString();
    final valueColor =
        (value == null || value.toString().isEmpty)
            ? Colors.grey[400]
            : Colors.grey[600];

    return Padding(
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
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  display,
                  style: TextStyle(
                    fontSize: 14,
                    color: valueColor,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static const _roleOptions = ['admin', 'user', 'support'];
  static const _roleLabels = {
    'admin': 'Admin',
    'user': 'User',
    'support': 'Support',
  };

  void _editRoleDialog(String current) {
    final isLight = Theme.of(context).brightness == Brightness.light;
    final themeColor = isLight ? Colors.teal[900]! : Colors.teal[100]!;
    String selected = _roleOptions.contains(current) ? current : 'user';

    showDialog(
      context: context,
      builder:
          (ctx) => StatefulBuilder(
            builder:
                (ctx, setStateDialog) => AlertDialog(
                  backgroundColor: isLight ? Colors.white : Colors.grey[900],
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(24),
                  ),
                  title: const Text('Edit Role'),
                  content: DropdownButtonFormField<String>(
                    value: selected,
                    decoration: InputDecoration(
                      filled: true,
                      fillColor: isLight ? Colors.grey[100] : Colors.grey[800],
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(24),
                        borderSide: BorderSide.none,
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 16,
                      ),
                    ),
                    items:
                        _roleOptions
                            .map(
                              (r) => DropdownMenuItem(
                                value: r,
                                child: Text(_roleLabels[r] ?? r),
                              ),
                            )
                            .toList(),
                    onChanged: (v) {
                      if (v != null) setStateDialog(() => selected = v);
                    },
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: const Text('Cancel'),
                    ),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: themeColor,
                      ),
                      onPressed: () async {
                        Navigator.pop(ctx);
                        await FirebaseFirestore.instance
                            .collection('users')
                            .doc(widget.userId)
                            .update({'role': selected});
                        if (mounted) {
                          setState(() => _details['role'] = selected);
                        }
                      },
                      child: const Text('Save'),
                    ),
                  ],
                ),
          ),
    );
  }

  Widget _editableTile(
    String label,
    dynamic value,
    IconData icon,
    Color themeColor,
  ) {
    final display =
        (value == null || value.toString().isEmpty)
            ? 'Not set'
            : _roleLabels[value.toString()] ?? value.toString();
    final valueColor =
        (value == null || value.toString().isEmpty)
            ? Colors.grey[400]
            : Colors.grey[600];

    return InkWell(
      onTap: () => _editRoleDialog(value?.toString() ?? ''),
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
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    display,
                    style: TextStyle(
                      fontSize: 14,
                      color: valueColor,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right, color: Colors.grey[400]),
          ],
        ),
      ),
    );
  }
}
