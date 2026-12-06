import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:uuid/uuid.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../services/local_db.dart';
import '../../services/notification_service.dart';
import '../../services/theme_notifier.dart';

class ManualLogPage extends StatefulWidget {
  const ManualLogPage({super.key});

  @override
  State<ManualLogPage> createState() => _ManualLogPageState();
}

class _ManualLogPageState extends State<ManualLogPage> {
  final _formKey = GlobalKey<FormState>();
  final _distanceController = TextEditingController();
  final _durationController = TextEditingController();
  final _stepsController = TextEditingController();

  String _selectedActivity = 'Walk';
  DateTime _selectedDate = DateTime.now();
  TimeOfDay _selectedTime = TimeOfDay.now();
  bool _isSaving = false;

  @override
  void dispose() {
    _distanceController.dispose();
    _durationController.dispose();
    _stepsController.dispose();
    super.dispose();
  }

  Future<void> _selectDate(BuildContext context) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
    );
    if (picked != null && picked != _selectedDate) {
      setState(() {
        _selectedDate = picked;
      });
    }
  }

  Future<void> _selectTime(BuildContext context) async {
    final TimeOfDay? picked = await showTimePicker(
      context: context,
      initialTime: _selectedTime,
    );
    if (picked != null && picked != _selectedTime) {
      setState(() {
        _selectedTime = picked;
      });
    }
  }

  int _calculateCalories(int durationMinutes, double distanceKm) {
    double met = 3.5; // Default Walk
    if (_selectedActivity == 'Run') met = 9.8;
    if (_selectedActivity == 'Hike') met = 6.0;
    if (_selectedActivity == 'Ride') met = 7.5;

    const double weightKg = 70.0;
    final double calories = (met * 3.5 * weightKg) / 200 * durationMinutes;
    return calories.toInt();
  }

  int _estimateSteps(double distanceKm) {
    if (_selectedActivity == 'Ride') return 0;
    final double stride = _selectedActivity == 'Run' ? 1.0 : 0.762;
    return (distanceKm * 1000 / stride).round();
  }

  Future<void> _saveLog() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSaving = true);

    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) return;

      final double distanceKm =
          double.tryParse(_distanceController.text) ?? 0.0;
      final double distanceMeters = distanceKm * 1000;
      final int durationMinutes = int.tryParse(_durationController.text) ?? 0;
      final int durationSeconds = durationMinutes * 60;

      int steps = int.tryParse(_stepsController.text) ?? 0;
      if (steps == 0 && _selectedActivity != 'Ride' && distanceMeters > 0) {
        steps = _estimateSteps(distanceKm);
      }

      final DateTime startDateTime = DateTime(
        _selectedDate.year,
        _selectedDate.month,
        _selectedDate.day,
        _selectedTime.hour,
        _selectedTime.minute,
      );
      final DateTime endDateTime = startDateTime.add(
        Duration(minutes: durationMinutes),
      );

      final session = LoggedSessionData(
        id: const Uuid().v4(),
        userId: user.uid,
        date: DateFormat('yyyy-MM-dd').format(_selectedDate),
        activityType: _selectedActivity,
        startTime: startDateTime.toIso8601String(),
        endTime: endDateTime.toIso8601String(),
        durationSeconds: durationSeconds,
        distanceMeters: distanceMeters,
        steps: steps,
        calories: _calculateCalories(durationMinutes, distanceKm),
      );

      await LocalDB.instance.saveLoggedSession(session);

      if (mounted) {
        Navigator.of(context).pop();
        NotificationService.showTopFlushbar('Activity logged successfully');
      }
    } catch (e) {
      if (mounted) {
        NotificationService.showTopFlushbar('Error saving log: $e');
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  static const _activityOptions = [
    {'value': 'Walk', 'icon': Symbols.directions_walk},
    {'value': 'Run', 'icon': Symbols.directions_run},
    {'value': 'Hike', 'icon': Symbols.hiking},
    {'value': 'Ride', 'icon': Symbols.directions_bike},
  ];

  String _fmtDate(DateTime d) =>
      '${d.day} ${['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'][d.month - 1]} ${d.year}';

  InputDecoration _inputDec(String hint) {
    final isLight = Theme.of(context).brightness == Brightness.light;
    final themeColor = isLight ? Colors.teal[900]! : Colors.teal[100]!;
    return InputDecoration(
      hintText: hint,
      filled: true,
      fillColor: isLight ? Colors.grey[100] : Colors.grey[800],
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(24),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(24),
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(24),
        borderSide: BorderSide(color: themeColor, width: 2),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(24),
        borderSide: const BorderSide(color: Colors.red),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(24),
        borderSide: const BorderSide(color: Colors.red, width: 2),
      ),
      contentPadding: const EdgeInsets.symmetric(vertical: 16, horizontal: 20),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isLight = Theme.of(context).brightness == Brightness.light;
    final themeColor = isLight ? Colors.teal[900]! : Colors.teal[100]!;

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
            builder:
                (context, mode, _) => IconButton(
                  icon: Icon(
                    mode == ThemeMode.light
                        ? Icons.brightness_4
                        : Icons.brightness_6,
                    color: themeColor,
                  ),
                  onPressed: ThemeNotifier.toggleTheme,
                ),
          ),
          const SizedBox(width: 16),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 40),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Text(
                  'Log Activity',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: themeColor,
                  ),
                ),
              ),
              const SizedBox(height: 24),

              // ── Activity type ────────────────────────────────────────
              Padding(
                padding: const EdgeInsets.only(left: 4),
                child: Text(
                  'Activity',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: themeColor,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children:
                    _activityOptions.map((a) {
                      final selected = _selectedActivity == a['value'];
                      return GestureDetector(
                        onTap:
                            () => setState(
                              () => _selectedActivity = a['value'] as String,
                            ),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 150),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color:
                                selected
                                    ? themeColor
                                    : (isLight
                                        ? Colors.grey[100]
                                        : Colors.grey[800]),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                a['icon'] as IconData,
                                size: 16,
                                color:
                                    selected
                                        ? (isLight
                                            ? Colors.white
                                            : Colors.black)
                                        : themeColor,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                a['value'] as String,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500,
                                  color:
                                      selected
                                          ? (isLight
                                              ? Colors.white
                                              : Colors.black)
                                          : null,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }).toList(),
              ),
              const SizedBox(height: 24),

              // ── Date & time ──────────────────────────────────────────
              Padding(
                padding: const EdgeInsets.only(left: 4),
                child: Text(
                  'Date & Time',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: themeColor,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: GestureDetector(
                      onTap: () => _selectDate(context),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 16,
                        ),
                        decoration: BoxDecoration(
                          color: isLight ? Colors.grey[100] : Colors.grey[800],
                          borderRadius: BorderRadius.circular(24),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Date',
                              style: TextStyle(
                                fontSize: 11,
                                color: Colors.grey[500],
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              _fmtDate(_selectedDate),
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: GestureDetector(
                      onTap: () => _selectTime(context),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 16,
                        ),
                        decoration: BoxDecoration(
                          color: isLight ? Colors.grey[100] : Colors.grey[800],
                          borderRadius: BorderRadius.circular(24),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Start Time',
                              style: TextStyle(
                                fontSize: 11,
                                color: Colors.grey[500],
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              _selectedTime.format(context),
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),

              // ── Duration ─────────────────────────────────────────────
              Padding(
                padding: const EdgeInsets.only(left: 4),
                child: Text(
                  'Duration',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: themeColor,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _durationController,
                      decoration: _inputDec('Minutes'),
                      keyboardType: TextInputType.number,
                      validator:
                          (v) => v == null || v.isEmpty ? 'Required' : null,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Padding(
                    padding: const EdgeInsets.only(left: 4),
                    child: Text(
                      'min',
                      style: TextStyle(
                        color: themeColor,
                        fontWeight: FontWeight.w600,
                        fontSize: 15,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),

              // ── Distance ─────────────────────────────────────────────
              Padding(
                padding: const EdgeInsets.only(left: 4),
                child: Text(
                  'Distance',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: themeColor,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _distanceController,
                      decoration: _inputDec('e.g. 5.0'),
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      validator:
                          (v) => v == null || v.isEmpty ? 'Required' : null,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Padding(
                    padding: const EdgeInsets.only(left: 4),
                    child: Text(
                      'km',
                      style: TextStyle(
                        color: themeColor,
                        fontWeight: FontWeight.w600,
                        fontSize: 15,
                      ),
                    ),
                  ),
                ],
              ),

              // ── Steps (not for Ride) ──────────────────────────────────
              if (_selectedActivity != 'Ride') ...[
                const SizedBox(height: 24),
                Padding(
                  padding: const EdgeInsets.only(left: 4),
                  child: Text(
                    'Steps',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: themeColor,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _stepsController,
                  decoration: _inputDec('Optional — will estimate if empty'),
                  keyboardType: TextInputType.number,
                ),
              ],

              const SizedBox(height: 32),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: themeColor,
                    minimumSize: const Size.fromHeight(56),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(24),
                    ),
                  ),
                  onPressed: _isSaving ? null : _saveLog,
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
                            'Log Activity',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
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
