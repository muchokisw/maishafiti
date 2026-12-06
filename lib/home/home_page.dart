import 'dart:async';
import 'package:another_flushbar/flushbar.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'dart:math' as math;
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';
import 'package:maishafiti/home/activity/charts.dart';
import '../services/local_db.dart';
import 'activity/track.dart';
import 'activity/manual_log.dart';
import '../services/health_service.dart';
import 'activity/clock.dart';
import 'package:material_symbols_icons/symbols.dart';
import '../discover/policies/policy_list.dart';
import 'user_home.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  late Future<Map<String, dynamic>> _dataFuture;
  final PageController _pageController = PageController(viewportFraction: 0.78);
  int _currentPage = 0;
  Timer? _debounceTimer;

  @override
  void initState() {
    super.initState();
    final User? user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      _dataFuture = _fetchData(user.uid);
      if (!kIsWeb) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _syncWithNativeHealth();
        });
      }
    }
    LocalDB.updateCounter.addListener(_onDataChanged);
    _dataFuture
        .then((_) {
          if (mounted) {
            WidgetsBinding.instance.addPostFrameCallback(
              (_) => _showSyncHint(),
            );
          }
        })
        .catchError((_) {
          // _fetchData errors are handled silently; FutureBuilder shows empty data.
        });
  }

  void _showSyncHint() {
    if (kIsWeb) return;
    if (!mounted) return;
    if (UserHome.currentTabIndex.value != 0) return;
    if (!UserHome.justSignedIn) return;
    UserHome.justSignedIn = false;
    final isLight = Theme.of(context).brightness == Brightness.light;
    Flushbar(
      messageText: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.swipe_down,
            color: isLight ? Colors.white : Colors.black,
            size: 20,
          ),
          const SizedBox(width: 8),
          Text(
            'Swipe down to sync',
            style: TextStyle(
              color: isLight ? Colors.white : Colors.black,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
      backgroundColor: isLight ? Colors.teal[900]! : Colors.teal[100]!,
      flushbarPosition: FlushbarPosition.TOP,
      margin: const EdgeInsets.all(16),
      borderRadius: BorderRadius.circular(12),
      duration: const Duration(seconds: 3),
    ).show(context);
  }

  void _syncWithNativeHealth() async {
    await HealthSyncService.instance.syncHealthData(requestPermissions: false);
  }

  Future<void> _refreshHomeData() async {
    final User? user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    if (!kIsWeb) {
      await HealthSyncService.instance.syncHealthData(requestPermissions: true);
    }

    if (!mounted) return;

    setState(() {
      _dataFuture = _fetchData(user.uid);
    });

    await _dataFuture;
  }

  void _onDataChanged() {
    // Debounce: health sync fires updateCounter up to 20+ times in quick
    // succession (one per day × metric type). Collapse all of them into a
    // single rebuild 600 ms after the last increment.
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 600), () {
      final User? user = FirebaseAuth.instance.currentUser;
      if (user != null && mounted) {
        setState(() {
          _dataFuture = _fetchData(user.uid);
        });
      }
    });
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    LocalDB.updateCounter.removeListener(_onDataChanged);
    _pageController.dispose();
    super.dispose();
  }

  void _openCharts(String metricKey, {ChartPeriod? period, DateTime? date}) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder:
            (_) => ChartsPage(
              initialMetricKey: metricKey,
              initialPeriod: period,
              initialDate: date,
            ),
      ),
    );
  }

  String _todayKey() {
    final DateTime now = DateTime.now();
    final String year = now.year.toString().padLeft(4, '0');
    final String month = now.month.toString().padLeft(2, '0');
    final String day = now.day.toString().padLeft(2, '0');
    return '$year-$month-$day';
  }

  Future<Map<String, dynamic>> _fetchData(String uid) async {
    await LocalDB.instance.syncUser(FirebaseAuth.instance.currentUser!);
    final goals = await LocalDB.instance.getGoals(uid);
    final logs = await LocalDB.instance.getLogs(uid);
    return {'goals': goals, 'logs': logs};
  }

  List<String> _getWeekKeys() {
    final now = DateTime.now();
    return List.generate(7, (index) {
      final date = now.subtract(Duration(days: 6 - index));
      final y = date.year.toString().padLeft(4, '0');
      final m = date.month.toString().padLeft(2, '0');
      final d = date.day.toString().padLeft(2, '0');
      return '$y-$m-$d';
    });
  }

  Widget _buildSkeletonLoader(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.only(top: 16, bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 16),
          const Center(
            child: _Skeleton(width: 210, height: 210, borderRadius: 105),
          ),
          const SizedBox(height: 24),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(
              4,
              (index) => const Padding(
                padding: EdgeInsets.symmetric(horizontal: 4),
                child: _Skeleton(width: 8, height: 8, borderRadius: 4),
              ),
            ),
          ),
          const SizedBox(height: 32),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: _Skeleton(
              width: MediaQuery.of(context).size.width,
              height: 180,
              borderRadius: 24,
            ),
          ),
          const SizedBox(height: 16),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 24),
            child: _Skeleton(width: 100, height: 24),
          ),
          const SizedBox(height: 16),
          ...List.generate(
            2,
            (index) => const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: _Skeleton(
                width: double.infinity,
                height: 160,
                borderRadius: 24,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final User? user = FirebaseAuth.instance.currentUser;
    final bool isLight = Theme.of(context).brightness == Brightness.light;
    final Color? achievedColor = isLight ? Colors.teal[900] : Colors.teal[100];
    final Color unachievedColor =
        isLight ? Colors.grey.shade200 : Colors.grey.shade800;
    final Color fabForegroundColor =
        isLight ? Colors.teal.shade900 : Colors.teal.shade100;

    if (user == null) {
      return const Center(child: Text('Sign in to view progress.'));
    }

    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: FloatingActionButton(
        heroTag: 'home_main_fab',
        backgroundColor: fabForegroundColor,
        foregroundColor: isLight ? Colors.white : Colors.black,
        elevation: 0,
        onPressed: () {
          showModalBottomSheet(
            context: context,
            isDismissible: true,
            enableDrag: true,
            backgroundColor: Colors.transparent,
            barrierColor: Colors.black26,
            builder: (ctx) {
              final isLightSheet =
                  Theme.of(context).brightness == Brightness.light;
              return Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 24),
                child: Container(
                  decoration: BoxDecoration(
                    color: isLightSheet ? Colors.grey[100] : Colors.grey[900],
                    borderRadius: BorderRadius.circular(28),
                  ),
                  padding: const EdgeInsets.fromLTRB(16, 20, 16, 32),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: Colors.grey[400],
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: [
                          _buildBottomMenuButton(
                            context,
                            label: 'Time',
                            icon: Symbols.alarm,
                            onPressed: () {
                              Navigator.pop(ctx);
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (context) => const ClockPage(),
                                ),
                              );
                            },
                          ),
                          _buildBottomMenuButton(
                            context,
                            label: 'Log',
                            icon: Symbols.edit_calendar,
                            onPressed: () {
                              Navigator.pop(ctx);
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (context) => const ManualLogPage(),
                                ),
                              );
                            },
                          ),
                          _buildBottomMenuButton(
                            context,
                            label: 'Track',
                            icon: Symbols.distance,
                            onPressed: () {
                              Navigator.pop(ctx);
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  settings: const RouteSettings(name: '/track'),
                                  builder: (context) => const TrackPage(),
                                ),
                              );
                            },
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
        child: const Icon(Symbols.add_2),
      ),
      body: SafeArea(
        child: FutureBuilder<Map<String, dynamic>>(
          future: _dataFuture,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting &&
                snapshot.data == null) {
              return _buildSkeletonLoader(context);
            }

            final Map<String, int> goals =
                snapshot.data?['goals'] as Map<String, int>? ?? {};
            final Map<String, Map<String, int>> logsByDate =
                snapshot.data?['logs'] as Map<String, Map<String, int>>? ?? {};
            final String dateKey = _todayKey();
            final Map<String, int> logs =
                logsByDate[dateKey] ?? <String, int>{};

            final List<_TrackerMetric> metrics = <_TrackerMetric>[
              _TrackerMetric(
                metricKey: 'steps',
                value: logs['steps'] ?? 0,
                goal: goals['steps'] ?? 0,
                label: 'Steps',
                valueSuffix: '',
                icon: Symbols.footprint,
              ),
              _TrackerMetric(
                metricKey: 'distanceMeters',
                value: logs['distanceMeters'] ?? 0,
                goal: goals['distanceMeters'] ?? 0,
                label: (logs['distanceMeters'] ?? 0) >= 1000 ? 'km' : 'Meters',
                valueSuffix: '',
                icon: Symbols.distance,
              ),
              _TrackerMetric(
                metricKey: 'calories',
                value: logs['calories'] ?? 0,
                goal: goals['calories'] ?? 0,
                label: 'Calories',
                valueSuffix: '',
                icon: Symbols.local_fire_department,
              ),
              _TrackerMetric(
                metricKey: 'fitiPoints',
                value: logs['fitiPoints'] ?? 0,
                goal: goals['fitiPoints'] ?? 0,
                label: 'Fiti Points',
                valueSuffix: '',
                icon: Symbols.heart_plus,
              ),
            ];

            final weekKeys = _getWeekKeys();
            final now = DateTime.now();

            return RefreshIndicator(
              onRefresh: _refreshHomeData,
              color: isLight ? Colors.teal[900] : Colors.teal[100],
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.only(top: 16, bottom: 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 16),
                    SizedBox(
                      height: 250,
                      child: PageView.builder(
                        controller: _pageController,
                        itemCount: metrics.length,
                        onPageChanged: (index) {
                          setState(() {
                            _currentPage = index;
                          });
                        },
                        itemBuilder: (context, index) {
                          final _TrackerMetric metric = metrics[index];
                          final double progress =
                              metric.goal <= 0
                                  ? 0
                                  : (metric.value / metric.goal).clamp(
                                    0.0,
                                    1.0,
                                  );

                          return AnimatedOpacity(
                            duration: const Duration(milliseconds: 300),
                            opacity: _currentPage == index ? 1.0 : 0.0,
                            child: AnimatedPadding(
                              duration: const Duration(milliseconds: 220),
                              curve: Curves.easeOut,
                              padding: EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: _currentPage == index ? 4 : 16,
                              ),
                              child: _GoalCircle(
                                progress: progress,
                                achievedColor: achievedColor!,
                                unachievedColor: unachievedColor,
                                value: metric.value,
                                valueSuffix: metric.valueSuffix,
                                labelText: metric.label,
                                icon: metric.icon,
                                metricKey: metric.metricKey,
                                onTap: () => _openCharts(metric.metricKey),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: List<Widget>.generate(metrics.length, (index) {
                        final bool active = _currentPage == index;
                        return GestureDetector(
                          onTap: () {
                            _pageController.animateToPage(
                              index,
                              duration: const Duration(milliseconds: 300),
                              curve: Curves.easeInOut,
                            );
                          },
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            margin: const EdgeInsets.symmetric(horizontal: 4),
                            width: active ? 20 : 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: active ? achievedColor : unachievedColor,
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                        );
                      }),
                    ),
                    const SizedBox(height: 32),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: _ActivityWeekCard(
                        title: 'Fiti Points',
                        icon: Symbols.heart_plus,
                        metricKey: 'fitiPoints',
                        logs: logsByDate,
                        goal: goals['fitiPoints'] ?? 0,
                        color: achievedColor!,
                        unachievedColor: unachievedColor,
                        weekKeys: weekKeys,
                        onTapTitle:
                            () => _openCharts(
                              'fitiPoints',
                              period: ChartPeriod.day,
                              date: now,
                            ),
                        onTapSummary:
                            () => _openCharts(
                              'fitiPoints',
                              period: ChartPeriod.week,
                              date: now,
                            ),
                        onTapDay:
                            (date) => _openCharts(
                              'fitiPoints',
                              period: ChartPeriod.day,
                              date: date,
                            ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Card(
                        elevation: 0,
                        margin: const EdgeInsets.only(bottom: 16),
                        color: const Color(0xFFC62828), // Jubilee Red
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(24),
                        ),
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(20),
                          child: Column(
                            children: [
                              GestureDetector(
                                onTap: () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder:
                                          (context) => const PolicyListPage(
                                            category: 'individual',
                                            title: 'Individual Policies',
                                          ),
                                    ),
                                  );
                                },
                                child: const Text(
                                  'Jubilee Health Insurance',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 20,
                                    fontWeight: FontWeight.bold,
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                              ),
                              const SizedBox(height: 8),
                              const Text(
                                'Discover the perfect medical cover for you and your loved ones to live free.',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 14,
                                ),
                                textAlign: TextAlign.center,
                              ),
                              const SizedBox(height: 20),
                              FilledButton(
                                onPressed: () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder:
                                          (context) => const PolicyListPage(
                                            category: 'individual',
                                            title: 'Individual Policies',
                                          ),
                                    ),
                                  );
                                },
                                style: FilledButton.styleFrom(
                                  backgroundColor: Colors.white,
                                  foregroundColor: const Color(0xFFC62828),
                                ),
                                child: const Text('Get Started'),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      child: Text(
                        'Activity',
                        style: Theme.of(context).textTheme.headlineSmall
                            ?.copyWith(fontWeight: FontWeight.bold),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Column(
                        children: [
                          _ActivityWeekCard(
                            title: 'Distance',
                            icon: Symbols.distance,
                            metricKey: 'distanceMeters',
                            logs: logsByDate,
                            goal: goals['distanceMeters'] ?? 0,
                            color: achievedColor,
                            unachievedColor: unachievedColor,
                            weekKeys: weekKeys,
                            onTapTitle:
                                () => _openCharts(
                                  'distanceMeters',
                                  period: ChartPeriod.day,
                                  date: now,
                                ),
                            onTapSummary:
                                () => _openCharts(
                                  'distanceMeters',
                                  period: ChartPeriod.week,
                                  date: now,
                                ),
                            onTapDay:
                                (date) => _openCharts(
                                  'distanceMeters',
                                  period: ChartPeriod.day,
                                  date: date,
                                ),
                          ),
                          _ActivityWeekCard(
                            title: 'Steps',
                            icon: Symbols.footprint,
                            metricKey: 'steps',
                            logs: logsByDate,
                            goal: goals['steps'] ?? 0,
                            color: achievedColor,
                            unachievedColor: unachievedColor,
                            weekKeys: weekKeys,
                            onTapTitle:
                                () => _openCharts(
                                  'steps',
                                  period: ChartPeriod.day,
                                  date: now,
                                ),
                            onTapSummary:
                                () => _openCharts(
                                  'steps',
                                  period: ChartPeriod.week,
                                  date: now,
                                ),
                            onTapDay:
                                (date) => _openCharts(
                                  'steps',
                                  period: ChartPeriod.day,
                                  date: date,
                                ),
                          ),
                          _ActivityWeekCard(
                            title: 'Calories',
                            icon: Symbols.local_fire_department,
                            metricKey: 'calories',
                            logs: logsByDate,
                            goal: goals['calories'] ?? 0,
                            color: achievedColor,
                            unachievedColor: unachievedColor,
                            weekKeys: weekKeys,
                            onTapTitle:
                                () => _openCharts(
                                  'calories',
                                  period: ChartPeriod.day,
                                  date: now,
                                ),
                            onTapSummary:
                                () => _openCharts(
                                  'calories',
                                  period: ChartPeriod.week,
                                  date: now,
                                ),
                            onTapDay:
                                (date) => _openCharts(
                                  'calories',
                                  period: ChartPeriod.day,
                                  date: date,
                                ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _Skeleton extends StatefulWidget {
  final double width;
  final double height;
  final double borderRadius;

  const _Skeleton({
    required this.width,
    required this.height,
    this.borderRadius = 8,
  });

  @override
  State<_Skeleton> createState() => _SkeletonState();
}

class _SkeletonState extends State<_Skeleton>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _animation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 1),
    )..repeat(reverse: true);
    _animation = Tween<double>(begin: 0.4, end: 0.8).animate(_controller);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isLight = Theme.of(context).brightness == Brightness.light;
    return FadeTransition(
      opacity: _animation,
      child: Container(
        width: widget.width,
        height: widget.height,
        decoration: BoxDecoration(
          color: isLight ? Colors.grey[300] : Colors.grey[800],
          borderRadius: BorderRadius.circular(widget.borderRadius),
        ),
      ),
    );
  }
}

Widget _buildBottomMenuButton(
  BuildContext context, {
  required String label,
  required IconData icon,
  required VoidCallback onPressed,
}) {
  final isLight = Theme.of(context).brightness == Brightness.light;
  final themeColor = isLight ? Colors.teal[900] : Colors.teal[100];

  return Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Icon(icon, size: 48, weight: 600, color: themeColor),
        ),
      ),
      const SizedBox(height: 4),
      Text(
        label,
        style: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: themeColor,
        ),
      ),
    ],
  );
}

class _ActivityWeekCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final String metricKey;
  final Map<String, Map<String, int>> logs;
  final int goal;
  final Color color;
  final Color unachievedColor;
  final List<String> weekKeys;
  final VoidCallback onTapTitle;
  final VoidCallback onTapSummary;
  final Function(DateTime) onTapDay;

  const _ActivityWeekCard({
    required this.title,
    required this.icon,
    required this.metricKey,
    required this.logs,
    required this.goal,
    required this.color,
    required this.unachievedColor,
    required this.weekKeys,
    required this.onTapTitle,
    required this.onTapSummary,
    required this.onTapDay,
  });

  @override
  Widget build(BuildContext context) {
    final bool isLight = Theme.of(context).brightness == Brightness.light;
    int total = 0;
    for (var key in weekKeys) {
      total += logs[key]?[metricKey] ?? 0;
    }

    String totalStr = '$total';
    String suffix = '';

    if (metricKey == 'distanceMeters') {
      if (total >= 1000) {
        totalStr = (total / 1000).toStringAsFixed(1);
        suffix = 'km';
      } else {
        suffix = 'm';
      }
    } else if (metricKey == 'moveMinutes') {
      suffix = 'mins';
    } else if (metricKey == 'fitiPoints') {
      totalStr = _formatShort(total);
    } else if (metricKey == 'steps') {
      totalStr = _formatShort(total);
    } else if (metricKey == 'calories') {
      totalStr = _formatShort(total);
    }

    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 16),
      color: isLight ? Colors.grey[100] : Theme.of(context).cardColor,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            InkWell(
              onTap: onTapTitle,
              borderRadius: BorderRadius.circular(8),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 8),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(icon, color: color, size: 22),
                    const SizedBox(width: 8),
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: color,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: InkWell(
                    onTap: onTapSummary,
                    borderRadius: BorderRadius.circular(12),
                    child: Padding(
                      padding: const EdgeInsets.all(8.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.baseline,
                              textBaseline: TextBaseline.alphabetic,
                              children: [
                                Text(
                                  totalStr,
                                  style: TextStyle(
                                    fontSize: 26,
                                    fontWeight: FontWeight.bold,
                                    color: color,
                                  ),
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  suffix,
                                  style: TextStyle(
                                    fontSize: 14,
                                    color: Colors.grey[600],
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Text(
                            'Past 7 days',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.grey[600],
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                InkWell(
                  onTap: onTapSummary,
                  borderRadius: BorderRadius.circular(12),
                  child: Padding(
                    padding: const EdgeInsets.all(8.0),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerRight,
                      child: SizedBox(
                        width: 170,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: List.generate(7, (index) {
                            final key = weekKeys[index];
                            final val = logs[key]?[metricKey] ?? 0;
                            final double progress =
                                goal <= 0 ? 0 : (val / goal).clamp(0.0, 1.0);
                            final date = DateTime.parse(key);
                            final dayLetter =
                                [
                                  'S',
                                  'M',
                                  'T',
                                  'W',
                                  'T',
                                  'F',
                                  'S',
                                ][date.weekday % 7];
                            final bool isToday = index == 6;

                            return Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(6),
                                  child: Container(
                                    width: 12,
                                    height: 44,
                                    color: unachievedColor,
                                    alignment: Alignment.bottomCenter,
                                    child: Container(
                                      width: 12,
                                      height: 44 * progress,
                                      color: color,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 8),
                                isToday
                                    ? Container(
                                      width: 20,
                                      height: 20,
                                      decoration: BoxDecoration(
                                        color: color,
                                        shape: BoxShape.circle,
                                      ),
                                      alignment: Alignment.center,
                                      child: Text(
                                        dayLetter,
                                        style: TextStyle(
                                          color:
                                              isLight
                                                  ? Colors.white
                                                  : Colors.black,
                                          fontSize: 10,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    )
                                    : Text(
                                      dayLetter,
                                      style: TextStyle(
                                        color: Colors.grey[600],
                                        fontSize: 10,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                              ],
                            );
                          }),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _TrackerMetric {
  const _TrackerMetric({
    required this.metricKey,
    required this.value,
    required this.goal,
    required this.label,
    required this.valueSuffix,
    required this.icon,
  });

  final String metricKey;
  final int value;
  final int goal;
  final String label;
  final String valueSuffix;
  final IconData icon;
}

String _formatShort(int v) => NumberFormat('#,###').format(v);

class _GoalCircle extends StatefulWidget {
  const _GoalCircle({
    required this.progress,
    required this.achievedColor,
    required this.unachievedColor,
    required this.value,
    required this.valueSuffix,
    required this.labelText,
    required this.onTap,
    required this.metricKey,
    this.icon,
  });

  final double progress;
  final Color achievedColor;
  final Color unachievedColor;
  final int value;
  final String valueSuffix;
  final String labelText;
  final VoidCallback onTap;
  final String metricKey;
  final IconData? icon;

  @override
  State<_GoalCircle> createState() => _GoalCircleState();
}

class _GoalCircleState extends State<_GoalCircle> {
  int _previousValue = 0;

  @override
  void didUpdateWidget(covariant _GoalCircle oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value != widget.value) {
      _previousValue = oldWidget.value;
    }
  }

  @override
  Widget build(BuildContext context) {
    const double size = 210;
    const double strokeWidth = 14;
    const double valueFontSize = 34;
    const double labelFontSize = 18;
    final Color defaultTextColor =
        Theme.of(context).textTheme.bodyLarge?.color ??
        Theme.of(context).colorScheme.onSurface;

    return Center(
      child: Container(
        width: size,
        height: size,
        decoration: const BoxDecoration(shape: BoxShape.circle),
        child: InkWell(
          onTap: widget.onTap,
          customBorder: const CircleBorder(),
          child: Stack(
            alignment: Alignment.center,
            children: [
              SizedBox(
                width: size,
                height: size,
                child: CircularProgressIndicator(
                  value: 1,
                  strokeWidth: strokeWidth,
                  color: widget.unachievedColor,
                ),
              ),
              SizedBox(
                width: size,
                height: size,
                child: CircularProgressIndicator(
                  value: math.max(widget.progress, 0.001),
                  strokeWidth: strokeWidth,
                  color: widget.achievedColor,
                  strokeCap: StrokeCap.round,
                ),
              ),
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TweenAnimationBuilder<double>(
                    tween: Tween<double>(
                      begin: _previousValue.toDouble(),
                      end: widget.value.toDouble(),
                    ),
                    duration: const Duration(milliseconds: 500),
                    curve: Curves.easeOutCubic,
                    onEnd: () {
                      _previousValue = widget.value;
                    },
                    builder: (context, animatedValue, _) {
                      final int shownValue = animatedValue.round();
                      final bool useShort =
                          widget.metricKey == 'steps' ||
                          widget.metricKey == 'calories' ||
                          widget.metricKey == 'fitiPoints';
                      final String renderedValue;
                      if (widget.metricKey == 'distanceMeters') {
                        if (shownValue >= 1000) {
                          final double km = shownValue / 1000;
                          renderedValue =
                              km == km.truncateToDouble()
                                  ? '${km.toInt()}'
                                  : km.toStringAsFixed(1);
                        } else {
                          renderedValue = '$shownValue';
                        }
                      } else if (useShort) {
                        renderedValue = NumberFormat(
                          '#,###',
                        ).format(shownValue);
                      } else {
                        renderedValue =
                            widget.valueSuffix.isEmpty
                                ? '$shownValue'
                                : '$shownValue${widget.valueSuffix}';
                      }

                      return Text(
                        renderedValue,
                        style: TextStyle(
                          fontSize: valueFontSize,
                          fontWeight: FontWeight.w700,
                          color: widget.achievedColor,
                          height: 1,
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 6),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (widget.icon != null) ...[
                        Icon(
                          widget.icon,
                          size: labelFontSize * 1.1,
                          color: widget.achievedColor,
                        ),
                        const SizedBox(width: 4),
                      ],
                      Text(
                        widget.metricKey == 'distanceMeters'
                            ? (widget.value >= 1000 ? 'km' : 'Meters')
                            : widget.labelText,
                        style: TextStyle(
                          fontSize: labelFontSize,
                          fontWeight: FontWeight.w600,
                          color: defaultTextColor.withValues(alpha: 0.5),
                          height: 1,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Today',
                    style: TextStyle(
                      fontSize: labelFontSize * 0.75,
                      fontWeight: FontWeight.w500,
                      color: defaultTextColor.withValues(alpha: 0.5),
                      height: 1,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
