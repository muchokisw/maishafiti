import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_symbols_icons/symbols.dart';
import '../services/local_db.dart';
import '../services/theme_notifier.dart';

class GoalsPage extends StatefulWidget {
  final String? initSection;
  const GoalsPage({super.key, this.initSection});

  @override
  State<GoalsPage> createState() => _GoalsPageState();
}

class _GoalsPageState extends State<GoalsPage> {
  late Future<Map<String, int>> _goalsFuture;
  final _activityKey = GlobalKey();
  final _nutritionKey = GlobalKey();
  final _recoveryKey = GlobalKey();
  final _scrollController = ScrollController();
  bool _scrollPending = false;

  @override
  void initState() {
    super.initState();
    _refreshGoals();
    if (widget.initSection != null) _scrollPending = true;
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToSection(String section) {
    GlobalKey? key;
    if (section == 'activity') key = _activityKey;
    if (section == 'nutrition') key = _nutritionKey;
    if (section == 'recovery') key = _recoveryKey;
    if (key == null) return;
    final ctx = key.currentContext;
    if (ctx != null) {
      Scrollable.ensureVisible(
        ctx,
        duration: const Duration(milliseconds: 400),
        curve: Curves.easeInOut,
      );
    }
  }

  void _refreshGoals() {
    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      _goalsFuture = LocalDB.instance.getGoals(user.uid);
    }
  }

  void _editGoalDialog(
    String key,
    String label,
    int currentValue,
    String unit,
  ) {
    final isLight = Theme.of(context).brightness == Brightness.light;
    final themeColor = isLight ? Colors.teal[900]! : Colors.teal[100]!;
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    // For sleep, we display in hours but store in minutes.
    // So we convert current minutes to hours for the controller.
    double displayValue = currentValue.toDouble();
    if (key == 'sleep') displayValue = currentValue / 60.0;

    final controller = TextEditingController(
      text:
          key == 'sleep'
              ? displayValue.toStringAsFixed(1)
              : currentValue.toString(),
    );

    showDialog(
      context: context,
      builder:
          (context) => Dialog(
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
                      'Edit $label Goal',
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
                      'Enter your daily goal ($unit)',
                      style: TextStyle(color: Colors.grey[600], fontSize: 14),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Builder(
                    builder: (context) {
                      final border = OutlineInputBorder(
                        borderRadius: BorderRadius.circular(24),
                        borderSide: BorderSide.none,
                      );
                      return TextField(
                        controller: controller,
                        autofocus: true,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(
                          filled: true,
                          fillColor:
                              isLight ? Colors.grey[100] : Colors.grey[800],
                          border: border,
                          enabledBorder: border,
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(24),
                            borderSide: BorderSide(color: themeColor, width: 2),
                          ),
                          errorBorder: border,
                          focusedErrorBorder: border,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 16,
                          ),
                        ),
                      );
                    },
                  ),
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
                          final newValue = double.tryParse(controller.text);
                          if (newValue != null) {
                            int finalValue = newValue.toInt();
                            if (key == 'sleep')
                              finalValue = (newValue * 60).toInt();

                            await LocalDB.instance.updateGoal(
                              user.uid,
                              key,
                              finalValue,
                            );
                            setState(() => _refreshGoals());
                          }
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
    );
  }

  @override
  Widget build(BuildContext context) {
    final isLight = Theme.of(context).brightness == Brightness.light;
    final themeColor = isLight ? Colors.teal[900] : Colors.teal[100];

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
          return FutureBuilder<Map<String, int>>(
            future: _goalsFuture,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return _GoalsSkeleton(
                  isLight: Theme.of(context).brightness == Brightness.light,
                );
              }
              final goals = snapshot.data ?? {};

              if (_scrollPending) {
                _scrollPending = false;
                WidgetsBinding.instance.addPostFrameCallback(
                  (_) => _scrollToSection(widget.initSection!),
                );
              }

              return SingleChildScrollView(
                controller: _scrollController,
                padding: const EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Text(
                        'Your Goals',
                        style: Theme.of(
                          context,
                        ).textTheme.headlineMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: themeColor,
                        ),
                      ),
                    ),
                    const SizedBox(height: 32),

                    // Fiti Points - Top, no section
                    _buildGoalTile(
                      'fitiPoints',
                      'Fiti Points',
                      goals['fitiPoints'] ?? 0,
                      'pts',
                      Symbols.heart_plus,
                      themeColor,
                    ),

                    const SizedBox(height: 32),
                    _buildSectionHeader('Activity', key: _activityKey),
                    _buildGoalTile(
                      'steps',
                      'Steps',
                      goals['steps'] ?? 0,
                      'steps',
                      Symbols.footprint,
                      themeColor,
                    ),
                    _buildGoalTile(
                      'distanceMeters',
                      'Distance',
                      goals['distanceMeters'] ?? 0,
                      'm',
                      Symbols.distance,
                      themeColor,
                    ),
                    _buildGoalTile(
                      'moveMinutes',
                      'Move Minutes',
                      goals['moveMinutes'] ?? 0,
                      'mins',
                      Symbols.schedule,
                      themeColor,
                    ),
                    _buildGoalTile(
                      'workoutMinutes',
                      'Workout',
                      goals['workoutMinutes'] ?? 0,
                      'mins',
                      Symbols.fitness_center,
                      themeColor,
                    ),

                    const SizedBox(height: 32),
                    _buildSectionHeader('Nutrition', key: _nutritionKey),
                    _buildGoalTile(
                      'waterMl',
                      'Water',
                      goals['waterMl'] ?? 0,
                      'ml',
                      Symbols.water_drop,
                      themeColor,
                    ),
                    _buildGoalTile(
                      'calories',
                      'Calories',
                      goals['calories'] ?? 0,
                      'kcal',
                      Symbols.local_fire_department,
                      themeColor,
                    ),

                    const SizedBox(height: 32),
                    _buildSectionHeader('Recovery', key: _recoveryKey),
                    _buildGoalTile(
                      'mindfulnessMinutes',
                      'Mindfulness',
                      goals['mindfulnessMinutes'] ?? 0,
                      'mins',
                      Symbols.mindfulness,
                      themeColor,
                    ),
                    _buildGoalTile(
                      'sleep',
                      'Sleep',
                      goals['sleep'] ?? 0,
                      'hrs',
                      Symbols.bedtime,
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

  Widget _buildSectionHeader(String title, {GlobalKey? key}) {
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

  Widget _buildGoalTile(
    String key,
    String label,
    int value,
    String unit,
    IconData icon,
    Color themeColor,
  ) {
    String displayValue = value.toString();
    if (key == 'sleep') {
      displayValue = (value / 60.0).toStringAsFixed(1);
    }

    return InkWell(
      onTap: () => _editGoalDialog(key, label, value, unit),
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
                    '$displayValue $unit',
                    style: TextStyle(
                      fontSize: 14,
                      color: Colors.grey[600],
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

// ─── Skeleton loader ──────────────────────────────────────────────────────────

class _GoalsSkeleton extends StatefulWidget {
  final bool isLight;
  const _GoalsSkeleton({required this.isLight});
  @override
  State<_GoalsSkeleton> createState() => _GoalsSkeletonState();
}

class _GoalsSkeletonState extends State<_GoalsSkeleton>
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
              ...['Activity', 'Nutrition', 'Recovery'].expand(
                (section) => [
                  _box(100, 20, c),
                  const SizedBox(height: 12),
                  ...List.generate(
                    3,
                    (_) => Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Row(
                        children: [
                          _box(36, 36, c, radius: 18),
                          const SizedBox(width: 12),
                          _box(120, 14, c),
                          const Spacer(),
                          _box(60, 14, c),
                          const SizedBox(width: 8),
                          Icon(Icons.chevron_right, color: base),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}
