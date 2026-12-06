import 'package:another_flushbar/flushbar.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../services/fitbit_service.dart';
import '../../services/health_service.dart';
import '../../services/theme_notifier.dart';

class DevicesPage extends StatefulWidget {
  const DevicesPage({super.key});

  @override
  State<DevicesPage> createState() => _DevicesPageState();
}

class _DevicesPageState extends State<DevicesPage> {
  final _uid = FirebaseAuth.instance.currentUser?.uid ?? '';

  bool _gfitConnected = false;
  bool _gfitLoading = true;
  bool _gfitSyncing = false;

  bool _healthSyncing = false;

  bool get _isIOS => !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

  String get _healthKey => _isIOS ? 'applehealth' : 'healthconnect';
  String get _healthName => _isIOS ? 'Apple Health' : 'Health Connect';

  @override
  void initState() {
    super.initState();
    _loadState();
  }

  Future<void> _loadState() async {
    final connected = await GoogleFitService.instance.isConnected();

    if (mounted) {
      setState(() {
        _gfitConnected = connected;
        _gfitLoading = false;
      });
    }
  }

  Future<void> _connectGfit() async {
    setState(() => _gfitLoading = true);
    try {
      final success = await GoogleFitService.instance.connect();
      if (mounted) {
        _showFlushbar(
          success ? 'Google Fit connected' : 'Connection cancelled',
        );
        await _loadState();
      }
    } catch (e) {
      if (mounted) {
        _showFlushbar('Could not connect to Google Fit. Please try again.');
        setState(() => _gfitLoading = false);
      }
    }
  }

  Future<void> _disconnectGfit() async {
    final confirmed = await _confirmDialog(
      title: 'Disconnect Google Fit?',
      body:
          'This removes the Google Fit connection. Your already-synced data will be kept.',
      confirm: 'Disconnect',
    );
    if (!confirmed) return;
    await GoogleFitService.instance.disconnect();
    if (mounted) {
      _showFlushbar('Google Fit disconnected');
      await _loadState();
    }
  }

  Future<void> _syncGfit() async {
    setState(() => _gfitSyncing = true);
    try {
      await GoogleFitService.instance.syncData();
      if (mounted) {
        _showFlushbar('Google Fit sync complete');
        await _loadState();
      }
    } catch (e) {
      if (mounted) _showFlushbar('Sync failed — ${e.toString()}');
    } finally {
      if (mounted) setState(() => _gfitSyncing = false);
    }
  }

  Future<void> _syncHealth() async {
    setState(() => _healthSyncing = true);
    try {
      await HealthSyncService.instance.syncHealthData(requestPermissions: true);

      if (_uid.isNotEmpty) {
        await FirebaseFirestore.instance
            .collection('devices')
            .doc(_uid)
            .collection('items')
            .doc(_healthKey)
            .set({
              'type': _healthKey,
              'displayName': _healthName,
              'connected': true,
              'lastSync': DateTime.now().millisecondsSinceEpoch,
              'syncedMetrics': [
                'steps',
                'calories',
                'distanceMeters',
                'moveMinutes',
              ],
            });
      }

      if (mounted) {
        _showFlushbar('$_healthName sync complete');
        await _loadState();
      }
    } catch (_) {
      if (mounted) _showFlushbar('Sync failed. Please try again.');
    } finally {
      if (mounted) setState(() => _healthSyncing = false);
    }
  }

  Future<bool> _confirmDialog({
    required String title,
    required String body,
    required String confirm,
  }) async {
    final result = await showDialog<bool>(
      context: context,
      builder:
          (ctx) => AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(24),
            ),
            title: Text(title),
            content: Text(body),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: Text(confirm),
              ),
            ],
          ),
    );
    return result ?? false;
  }

  void _showFlushbar(String msg) {
    final isLight = Theme.of(context).brightness == Brightness.light;
    Flushbar<void>(
      messageText: Text(
        msg,
        textAlign: TextAlign.center,
        style: TextStyle(
          color: isLight ? Colors.white : Colors.black,
          fontWeight: FontWeight.bold,
        ),
      ),
      flushbarPosition: FlushbarPosition.TOP,
      duration: const Duration(seconds: 3),
      backgroundColor: isLight ? Colors.teal[900]! : Colors.teal[100]!,
      margin: const EdgeInsets.all(16),
      borderRadius: BorderRadius.circular(12),
    ).show(context);
  }

  @override
  Widget build(BuildContext context) {
    final isLight = Theme.of(context).brightness == Brightness.light;
    final themeColor = isLight ? Colors.teal[900]! : Colors.teal[100]!;
    final textOnTheme = isLight ? Colors.white : Colors.black;
    final cardColor = isLight ? Colors.grey[100]! : Theme.of(context).cardColor;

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
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          Text(
            'Devices & Apps',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.bold,
              color: themeColor,
            ),
          ),
          const SizedBox(height: 20),

          // ── Health Connect / Apple Health ─────────────────────────
          _DeviceTile(
            cardColor: cardColor,
            themeColor: themeColor,
            textOnTheme: textOnTheme,
            icon: _isIOS ? Icons.favorite : Symbols.health_cross,
            title: _healthName,
            subtitle:
                _isIOS
                    ? 'Syncs steps, calories, distance and workouts from Apple Health on your iPhone.'
                    : 'Syncs steps, calories, distance and workouts from Health Connect on your Android device.',
            syncing: _healthSyncing,
            actions: [
              _ActionButton(
                label: 'Sync Now',
                themeColor: themeColor,
                textOnTheme: textOnTheme,
                loading: _healthSyncing,
                onPressed: _syncHealth,
              ),
            ],
          ),

          const SizedBox(height: 12),

          // ── Google Fit & Fitbit ───────────────────────────────────────
          _DeviceTile(
            cardColor: cardColor,
            themeColor: themeColor,
            textOnTheme: textOnTheme,
            icon: Symbols.fitness_tracker,
            title: 'Google Fit & Fitbit',
            subtitle:
                'Syncs steps, calories, distance and active minutes from Google Fit. Fitbit devices sync automatically once the Fitbit app connects to Google Fit.',
            syncing: _gfitSyncing,
            actions:
                _gfitLoading
                    ? [
                      SizedBox(
                        width: 28,
                        height: 28,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          color: themeColor,
                        ),
                      ),
                    ]
                    : _gfitConnected
                    ? [
                      _ActionButton(
                        label: 'Sync Now',
                        themeColor: themeColor,
                        textOnTheme: textOnTheme,
                        loading: _gfitSyncing,
                        onPressed: _syncGfit,
                      ),
                      const SizedBox(width: 8),
                      _ActionButton(
                        label: 'Disconnect',
                        themeColor: Colors.red[700]!,
                        textOnTheme: Colors.white,
                        loading: false,
                        onPressed: _disconnectGfit,
                      ),
                    ]
                    : [
                      _ActionButton(
                        label: 'Connect',
                        themeColor: themeColor,
                        textOnTheme: textOnTheme,
                        loading: false,
                        onPressed: _connectGfit,
                      ),
                    ],
          ),

          const SizedBox(height: 12),

          // ── Pixel Watch / Wear OS ─────────────────────────────────
          _DeviceTile(
            cardColor: cardColor,
            themeColor: themeColor,
            textOnTheme: textOnTheme,
            icon: Symbols.watch,
            title: 'Pixel Watch / Wear OS',
            subtitle:
                'Data syncs automatically via Health Connect. Keep your watch paired to your phone and tap "Sync Now" above.',
            syncing: false,
            actions: const [],
          ),
        ],
      ),
    );
  }
}

// ── Reusable tile ─────────────────────────────────────────────────────────────

class _DeviceTile extends StatelessWidget {
  final Color cardColor;
  final Color themeColor;
  final Color textOnTheme;
  final IconData icon;
  final String title;
  final String subtitle;
  final bool syncing;
  final List<Widget> actions;

  const _DeviceTile({
    required this.cardColor,
    required this.themeColor,
    required this.textOnTheme,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.syncing,
    required this.actions,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0,
      color: cardColor,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Icon(icon, color: themeColor, size: 36),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    title,
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                      color: themeColor,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(subtitle, style: const TextStyle(fontSize: 13, height: 1.5)),
            if (actions.isNotEmpty) ...[
              const SizedBox(height: 16),
              Row(mainAxisAlignment: MainAxisAlignment.end, children: actions),
            ],
          ],
        ),
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  final String label;
  final Color themeColor;
  final Color textOnTheme;
  final bool loading;
  final VoidCallback onPressed;

  const _ActionButton({
    required this.label,
    required this.themeColor,
    required this.textOnTheme,
    required this.loading,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return FilledButton(
      onPressed: loading ? null : onPressed,
      style: FilledButton.styleFrom(
        backgroundColor: themeColor,
        foregroundColor: textOnTheme,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      ),
      child:
          loading
              ? SizedBox(
                width: 15,
                height: 15,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: textOnTheme,
                ),
              )
              : Text(label),
    );
  }
}
