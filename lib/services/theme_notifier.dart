import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ThemeNotifier {
  ThemeNotifier._();

  static const _kThemeKey = 'theme_mode';

  static final ValueNotifier<ThemeMode> themeMode = ValueNotifier(
    ThemeMode.light,
  );

  /// Call in main() before runApp() to restore theme with zero flicker.
  static Future<void> loadFromLocal() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_kThemeKey);
    if (saved == 'dark') themeMode.value = ThemeMode.dark;
  }

  /// Call after Firebase is initialised + a user is authenticated.
  /// Reads `settings/{uid}/theme` from Firestore, applies it, and refreshes local cache.
  static Future<void> loadSavedTheme() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    try {
      final snap =
          await FirebaseFirestore.instance
              .collection('settings')
              .doc(uid)
              .get();
      if (snap.exists) {
        final isDark = snap.data()?['theme']?.toString() == 'dark';
        themeMode.value = isDark ? ThemeMode.dark : ThemeMode.light;
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(_kThemeKey, isDark ? 'dark' : 'light');
      }
    } catch (_) {
      // Fall back to locally cached value on any error
    }
  }

  /// Toggle theme and persist the preference both locally and to RTDB.
  static Future<void> toggleTheme() async {
    themeMode.value =
        themeMode.value == ThemeMode.light ? ThemeMode.dark : ThemeMode.light;
    _persist();
  }

  static void _persist() {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    final isDark = themeMode.value == ThemeMode.dark;
    final value = isDark ? 'dark' : 'light';
    // Write local cache immediately (fire-and-forget)
    SharedPreferences.getInstance().then((p) => p.setString(_kThemeKey, value));
    if (uid == null) return;
    FirebaseFirestore.instance.collection('settings').doc(uid).set({
      'theme': value,
    }, SetOptions(merge: true));
  }
}
