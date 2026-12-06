import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';
import 'package:material_symbols_icons/symbols.dart';
import '../../services/local_db.dart';
import '../../services/theme_notifier.dart';
import 'activity_summary.dart';
import 'journal.dart';

enum ChartPeriod { day, week, month, year }

class ChartsPage extends StatefulWidget {
  final String initialMetricKey;
  final ChartPeriod? initialPeriod;
  final DateTime? initialDate;

  const ChartsPage({
    super.key,
    required this.initialMetricKey,
    this.initialPeriod,
    this.initialDate,
  });

  @override
  State<ChartsPage> createState() => _ChartsPageState();
}

class _ChartsPageState extends State<ChartsPage> {
  late ChartPeriod _selectedPeriod;
  late String _metricKey;
  late Future<Map<String, dynamic>> _dataFuture;

  static const int _maxPages = 10000;
  late final PageController _pageController;
  late int _currentCarouselIndex;

  final List<String> _metrics = [
    'steps',
    'distanceMeters',
    'calories',
    'fitiPoints',
  ];

  @override
  void initState() {
    super.initState();
    _metricKey = widget.initialMetricKey;
    _dataFuture = _fetchData();
    _selectedPeriod = widget.initialPeriod ?? ChartPeriod.week;

    if (widget.initialDate != null) {
      _currentCarouselIndex = _calculateInitialIndex(
        _selectedPeriod,
        widget.initialDate!,
      );
    } else {
      _currentCarouselIndex = _maxPages - 1;
    }
    _pageController = PageController(initialPage: _currentCarouselIndex);
  }

  int _calculateInitialIndex(ChartPeriod period, DateTime date) {
    final now = DateTime.now();
    if (period == ChartPeriod.day) {
      final normalizedNow = DateTime(now.year, now.month, now.day);
      final normalizedTarget = DateTime(date.year, date.month, date.day);
      final offset = normalizedNow.difference(normalizedTarget).inDays;
      return (_maxPages - 1) - offset;
    } else if (period == ChartPeriod.week) {
      final monOffset = now.weekday - 1;
      final mondayOfCurrent = DateTime(
        now.year,
        now.month,
        now.day,
      ).subtract(Duration(days: monOffset));
      final targetMonOffset = date.weekday - 1;
      final mondayOfTarget = DateTime(
        date.year,
        date.month,
        date.day,
      ).subtract(Duration(days: targetMonOffset));
      final offset =
          (mondayOfCurrent.difference(mondayOfTarget).inDays / 7).round();
      return (_maxPages - 1) - offset;
    } else if (period == ChartPeriod.month) {
      final offset = (now.year - date.year) * 12 + (now.month - date.month);
      return (_maxPages - 1) - offset;
    }
    return _maxPages - 1;
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<Map<String, dynamic>> _fetchData() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return {};
    await LocalDB.instance.syncUser(user);
    final goals = await LocalDB.instance.getGoals(user.uid);
    final logs = await LocalDB.instance.getLogs(user.uid);
    final sessions = await LocalDB.instance.getLiveSessions(user.uid);
    final hourlyLogs = await LocalDB.instance.getAllHourlyLogs(user.uid);
    return {
      'goals': goals,
      'logs': logs,
      'sessions': sessions,
      'hourlyLogs': hourlyLogs,
    };
  }

  String _getMetricLabel(String key) {
    switch (key) {
      case 'steps':
        return 'Steps';
      case 'distanceMeters':
        return 'Distance';
      case 'calories':
        return 'Calories';
      case 'fitiPoints':
        return 'Fiti Points';
      default:
        return key;
    }
  }

  String _getMetricSuffix(String key) {
    switch (key) {
      case 'steps':
        return 'steps';
      case 'distanceMeters':
        return 'm';
      case 'calories':
        return 'kcal';
      case 'fitiPoints':
        return 'pts';
      default:
        return '';
    }
  }

  IconData _getMetricIcon(String key) {
    switch (key) {
      case 'steps':
        return Symbols.footprint;
      case 'distanceMeters':
        return Symbols.distance;
      case 'calories':
        return Symbols.local_fire_department;
      case 'fitiPoints':
        return Symbols.heart_plus;
      default:
        return Icons.bar_chart;
    }
  }

  void _navigateToPeriod(ChartPeriod period, DateTime date) {
    setState(() {
      _selectedPeriod = period;
      _currentCarouselIndex = _calculateInitialIndex(period, date);
      _pageController.jumpToPage(_currentCarouselIndex);
    });
  }

  @override
  Widget build(BuildContext context) {
    final isLight = Theme.of(context).brightness == Brightness.light;
    final themeColor = isLight ? Colors.teal[900] : Colors.teal[100];
    final unachievedColor =
        isLight ? Colors.grey.shade200 : Colors.grey.shade800;

    return Scaffold(
      extendBody: true,
      appBar: AppBar(
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios, color: themeColor!),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: null,
        centerTitle: true,
        toolbarHeight: 72,
        actions: [
          IconButton(
            tooltip: 'Activity journal',
            icon: Icon(Symbols.article, color: themeColor),
            onPressed:
                () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const JournalPage()),
                ),
          ),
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
      body: FutureBuilder<Map<String, dynamic>>(
        future: _dataFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return _ChartsSkeleton(isLight: isLight, themeColor: themeColor);
          }
          if (!snapshot.hasData || snapshot.data!.isEmpty) {
            return Stack(
              children: [
                const Center(child: Text('No data found.')),
                Positioned(
                  bottom: 24,
                  left: 24,
                  right: 24,
                  child: _buildFloatingNavBar(isLight, themeColor),
                ),
              ],
            );
          }

          final logs = snapshot.data!['logs'] as Map<String, Map<String, int>>;
          final sessions =
              snapshot.data!['sessions'] as Map<String, LiveSessionData>;
          final hourlyLogs =
              snapshot.data!['hourlyLogs']
                  as Map<String, Map<int, Map<String, int>>>;

          return Stack(
            children: [
              SingleChildScrollView(
                padding: const EdgeInsets.only(bottom: 120),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 24,
                          vertical: 8,
                        ),
                        child: Text(
                          _getMetricLabel(_metricKey),
                          textAlign: TextAlign.center,
                          style: Theme.of(
                            context,
                          ).textTheme.headlineMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                            color: themeColor,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    _buildPeriodSelector(themeColor),
                    const SizedBox(height: 16),
                    SizedBox(
                      height: 240,
                      child: PageView.builder(
                        controller: _pageController,
                        itemCount: _maxPages,
                        onPageChanged:
                            (index) =>
                                setState(() => _currentCarouselIndex = index),
                        itemBuilder: (context, index) {
                          final int offset = (_maxPages - 1) - index;
                          final data = _generatePeriodData(
                            offset,
                            logs,
                            sessions,
                            hourlyLogs,
                          );
                          return _buildChart(data, themeColor);
                        },
                      ),
                    ),
                    const SizedBox(height: 12),
                    _buildCarouselDots(themeColor, unachievedColor),
                    const SizedBox(height: 24),
                    _buildDetails(
                      _generatePeriodData(
                        (_maxPages - 1) - _currentCarouselIndex,
                        logs,
                        sessions,
                        hourlyLogs,
                      ),
                      themeColor,
                    ),
                  ],
                ),
              ),
              Positioned(
                bottom: 24,
                left: 24,
                right: 24,
                child: _buildFloatingNavBar(isLight, themeColor),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildFloatingNavBar(bool isLight, Color? themeColor) {
    final cardColor = isLight ? Colors.grey[100] : Theme.of(context).cardColor;
    final pillColor = isLight ? Colors.teal[900]! : Colors.teal[100]!;
    final iconOnPill = isLight ? Colors.white : Colors.black;
    return Container(
      height: 84,
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(32),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children:
            _metrics.map((metric) {
              final isSelected = _metricKey == metric;
              return GestureDetector(
                onTap: () => setState(() => _metricKey = metric),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: isSelected ? pillColor : Colors.transparent,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Icon(
                    _getMetricIcon(metric),
                    color: isSelected ? iconOnPill : themeColor,
                    size: 24,
                  ),
                ),
              );
            }).toList(),
      ),
    );
  }

  Widget _buildPeriodSelector(Color? themeColor) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children:
          ChartPeriod.values.map((period) {
            final label =
                period.name[0].toUpperCase() + period.name.substring(1);
            final isSelected = _selectedPeriod == period;
            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child:
                  isSelected
                      ? FilledButton(
                        onPressed: () {},
                        style: FilledButton.styleFrom(
                          backgroundColor: themeColor,
                        ),
                        child: Text(label),
                      )
                      : TextButton(
                        onPressed: () {
                          setState(() {
                            _selectedPeriod = period;
                            _currentCarouselIndex = _maxPages - 1;
                            _pageController.jumpToPage(_maxPages - 1);
                          });
                        },
                        child: Text(label),
                      ),
            );
          }).toList(),
    );
  }

  Widget _buildCarouselDots(Color? activeColor, Color idleColor) {
    final int activeDotIndex = _currentCarouselIndex % 5;

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(5, (index) {
        final bool active = activeDotIndex == index;
        return AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          margin: const EdgeInsets.symmetric(horizontal: 4),
          width: active ? 20 : 8,
          height: 8,
          decoration: BoxDecoration(
            color: active ? activeColor : idleColor,
            borderRadius: BorderRadius.circular(10),
          ),
        );
      }),
    );
  }

  Widget _buildChart(List<_ChartData> data, Color? color) {
    if (data.isEmpty) return const Center(child: Text(''));

    final double maxVal = data
        .map((e) => e.value)
        .fold(0.0, (prev, curr) => curr > prev ? curr.toDouble() : prev);
    final finalMax = maxVal == 0 ? 100.0 : maxVal * 1.1;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Column(
        children: [
          Text(
            data.first.periodTitle ?? '',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.bold,
              color: Colors.grey[600],
            ),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              crossAxisAlignment: CrossAxisAlignment.end,
              children:
                  data.map((d) {
                    final double heightFactor = d.value / finalMax;
                    final bool showBar = d.value > 0;
                    return Expanded(
                      child: GestureDetector(
                        onTap: () {
                          if (d.value > 0) {
                            _handleChartTap(d);
                          }
                        },
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            Expanded(
                              child: Container(
                                width:
                                    _selectedPeriod == ChartPeriod.month
                                        ? 4
                                        : 12,
                                alignment: Alignment.bottomCenter,
                                child:
                                    showBar
                                        ? LayoutBuilder(
                                          builder: (context, constraints) {
                                            final barWidth =
                                                _selectedPeriod ==
                                                        ChartPeriod.month
                                                    ? 4.0
                                                    : 12.0;
                                            final calculatedHeight =
                                                heightFactor *
                                                constraints.maxHeight;
                                            // If the value is very small, force it to be a circle (ball)
                                            final finalHeight = math.max(
                                              calculatedHeight,
                                              barWidth,
                                            );

                                            return Container(
                                              width: barWidth,
                                              height: finalHeight,
                                              decoration: BoxDecoration(
                                                color: color,
                                                borderRadius:
                                                    BorderRadius.circular(
                                                      barWidth / 2,
                                                    ),
                                              ),
                                            );
                                          },
                                        )
                                        : const SizedBox.shrink(),
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              d.label,
                              style: TextStyle(
                                fontSize: 9,
                                color: Colors.grey[600],
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }).toList(),
            ),
          ),
        ],
      ),
    );
  }

  void _handleChartTap(_ChartData d) {
    switch (_selectedPeriod) {
      case ChartPeriod.day:
        if (d.sessions.isNotEmpty) {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder:
                  (context) => ActivitySummaryPage(session: d.sessions.first),
            ),
          );
        }
        break;
      case ChartPeriod.week:
        _navigateToPeriod(ChartPeriod.day, d.date!);
        break;
      case ChartPeriod.month:
        _navigateToPeriod(ChartPeriod.day, d.date!);
        break;
      case ChartPeriod.year:
        _navigateToPeriod(ChartPeriod.month, d.date!);
        break;
    }
  }

  List<_ChartData> _generatePeriodData(
    int offset,
    Map<String, Map<String, int>> logs,
    Map<String, LiveSessionData> sessions,
    Map<String, Map<int, Map<String, int>>> hourlyLogs,
  ) {
    final now = DateTime.now();
    List<_ChartData> pageData = [];
    String periodTitle = '';

    switch (_selectedPeriod) {
      case ChartPeriod.day:
        final date = now.subtract(Duration(days: offset));
        periodTitle = DateFormat('EEEE, d MMM yyyy').format(date);
        final dateStr = DateFormat('yyyy-MM-dd').format(date);
        final hourlyForDate = hourlyLogs[dateStr] ?? {};
        for (int h = 0; h < 24; h++) {
          // Prefer hourly log value (includes session + any pedometer data);
          // fall back to computing from sessions for older records.
          int hVal = hourlyForDate[h]?[_metricKey] ?? 0;
          List<LiveSessionData> hourSessions = [];
          sessions.forEach((id, s) {
            if (s.date == dateStr) {
              final start = DateTime.parse(s.startTime);
              if (start.hour == h) {
                hourSessions.add(s);
                if (hVal == 0) {
                  if (_metricKey == 'steps') hVal += s.steps;
                  if (_metricKey == 'distanceMeters')
                    hVal += s.distanceMeters.toInt();
                  if (_metricKey == 'calories') hVal += s.calories;
                  if (_metricKey == 'fitiPoints') hVal += s.fitiPoints;
                }
              }
            }
          });
          pageData.add(
            _ChartData(
              label: h % 6 == 0 ? '$h' : '',
              fullLabel: 'at ${h.toString().padLeft(2, '0')}:00',
              value: hVal,
              periodTitle: periodTitle,
              date: DateTime(date.year, date.month, date.day, h),
              sessions: hourSessions,
            ),
          );
        }
        break;

      case ChartPeriod.week:
        final monOffset = now.weekday - 1;
        final monday = now
            .subtract(Duration(days: monOffset))
            .subtract(Duration(days: offset * 7));
        final sunday = monday.add(const Duration(days: 6));
        periodTitle =
            '${DateFormat('d MMM').format(monday)} - ${DateFormat('d MMM yyyy').format(sunday)}';

        for (int i = 0; i < 7; i++) {
          final date = monday.add(Duration(days: i));
          final key = DateFormat('yyyy-MM-dd').format(date);
          final val = logs[key]?[_metricKey] ?? 0;
          pageData.add(
            _ChartData(
              label: DateFormat('E').format(date)[0],
              fullLabel: DateFormat('EEEE, d MMM yyyy').format(date),
              value: val,
              periodTitle: periodTitle,
              date: date,
            ),
          );
        }
        break;

      case ChartPeriod.month:
        final date = DateTime(now.year, now.month - offset, 1);
        final lastDay = DateTime(date.year, date.month + 1, 0).day;
        periodTitle = DateFormat('MMMM yyyy').format(date);

        for (int i = 1; i <= lastDay; i++) {
          final d = DateTime(date.year, date.month, i);
          final key = DateFormat('yyyy-MM-dd').format(d);
          final val = logs[key]?[_metricKey] ?? 0;
          pageData.add(
            _ChartData(
              label: i % 7 == 1 || i == lastDay ? '$i' : '',
              fullLabel: DateFormat('d MMMM yyyy').format(d),
              value: val,
              periodTitle: periodTitle,
              date: d,
            ),
          );
        }
        break;

      case ChartPeriod.year:
        final yDate = DateTime(now.year - offset, 1, 1);
        periodTitle = DateFormat('yyyy').format(yDate);
        for (int m = 1; m <= 12; m++) {
          final mDate = DateTime(yDate.year, m, 1);
          int mTotal = 0;
          logs.forEach((key, metrics) {
            final logDate = DateTime.parse(key);
            if (logDate.year == mDate.year && logDate.month == mDate.month) {
              mTotal += metrics[_metricKey] ?? 0;
            }
          });
          pageData.add(
            _ChartData(
              label: DateFormat('MMM').format(mDate)[0],
              fullLabel: DateFormat('MMMM yyyy').format(mDate),
              value: mTotal,
              periodTitle: periodTitle,
              date: mDate,
            ),
          );
        }
        break;
    }
    return pageData;
  }

  Widget _buildDetails(List<_ChartData> data, Color? themeColor) {
    List<Widget> items = [];

    if (_selectedPeriod == ChartPeriod.month) {
      final int chunks = (data.length / 7).ceil();
      for (int i = 0; i < chunks; i++) {
        final startIdx = i * 7;
        final endIdx = math.min(startIdx + 7, data.length) - 1;

        final d1 = data[startIdx].date!;
        final d2 = data[endIdx].date!;

        final String range =
            "${DateFormat('MMM d').format(d1)} - ${DateFormat('d').format(d2)}";
        final weekTotal = data
            .sublist(startIdx, endIdx + 1)
            .map((e) => e.value)
            .fold(0, (a, b) => a + b);

        if (weekTotal > 0) {
          items.add(
            _buildDetailItem(
              range,
              '$weekTotal',
              themeColor,
              onTap: () {
                _navigateToPeriod(ChartPeriod.week, d1);
              },
            ),
          );
        }
      }
    } else if (_selectedPeriod == ChartPeriod.day) {
      items =
          data.where((d) => d.value > 0).toList().reversed.expand((d) {
            return d.sessions.map((s) {
              return _buildDetailItem(
                '${s.activityType} at ${DateFormat('HH:mm').format(DateTime.parse(s.startTime))}',
                '${NumberFormat('#,###').format(_getMetricValue(s))} ${_getMetricSuffix(_metricKey)}',
                themeColor,
                icon: _getActivityIcon(s.activityType),
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => ActivitySummaryPage(session: s),
                    ),
                  );
                },
              );
            });
          }).toList();
    } else {
      items =
          data.where((d) => d.value > 0).toList().reversed.map((d) {
            return _buildDetailItem(
              d.fullLabel ?? d.label,
              '${NumberFormat('#,###').format(d.value)} ${_getMetricSuffix(_metricKey)}',
              themeColor,
              onTap: () {
                _handleChartTap(d);
              },
            );
          }).toList();
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (items.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 20),
              child: Text('', style: TextStyle(color: Colors.grey)),
            )
          else
            ...items,
          const SizedBox(height: 48),
        ],
      ),
    );
  }

  int _getMetricValue(LiveSessionData s) {
    switch (_metricKey) {
      case 'steps':
        return s.steps;
      case 'distanceMeters':
        return s.distanceMeters.toInt();
      case 'calories':
        return s.calories;
      case 'fitiPoints':
        return s.fitiPoints;
      default:
        return 0;
    }
  }

  IconData _getActivityIcon(String type) {
    final t = type.toLowerCase();
    if (t.contains('run')) return Symbols.directions_run;
    if (t.contains('walk')) return Symbols.directions_walk;
    if (t.contains('bike') || t.contains('cycl') || t.contains('ride'))
      return Symbols.directions_bike;
    if (t.contains('swim')) return Symbols.pool;
    if (t.contains('hike')) return Symbols.hiking;
    return Symbols.fitness_center;
  }

  Widget _buildDetailItem(
    String title,
    String value,
    Color? themeColor, {
    VoidCallback? onTap,
    IconData? icon,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
        child: Row(
          children: [
            Icon(
              icon ?? _getMetricIcon(_metricKey),
              color: themeColor,
              size: 24,
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    value,
                    style: TextStyle(
                      fontSize: 14,
                      color: Colors.grey[600],
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ChartData {
  final String label;
  final String? fullLabel;
  final int value;
  final String? periodTitle;
  final DateTime? date;
  final List<LiveSessionData> sessions;
  _ChartData({
    required this.label,
    this.fullLabel,
    required this.value,
    this.periodTitle,
    this.date,
    this.sessions = const [],
  });
}

// ─── Skeleton loader ─────────────────────────────────────────────────────────

class _ChartsSkeleton extends StatefulWidget {
  final bool isLight;
  final Color? themeColor;
  const _ChartsSkeleton({required this.isLight, required this.themeColor});

  @override
  State<_ChartsSkeleton> createState() => _ChartsSkeletonState();
}

class _ChartsSkeletonState extends State<_ChartsSkeleton>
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

  Widget _box(double w, double h, Color c, {double radius = 8}) => Container(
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
    final cardColor =
        widget.isLight ? Colors.grey[100]! : Theme.of(context).cardColor;
    return AnimatedBuilder(
      animation: _anim,
      builder: (_, __) {
        final c = base.withOpacity(_anim.value + 0.3);
        return Stack(
          children: [
            SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 120),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Metric title placeholder — centered to match live layout
                  Center(child: _box(140, 28, c, radius: 8)),
                  const SizedBox(height: 16),
                  // Period selector placeholders
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(
                      4,
                      (_) => Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: _box(64, 32, c, radius: 16),
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  // Chart bars area
                  Container(
                    height: 240,
                    decoration: BoxDecoration(
                      color: c,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: List.generate(7, (i) {
                        final heights = [
                          120.0,
                          160.0,
                          80.0,
                          200.0,
                          140.0,
                          180.0,
                          100.0,
                        ];
                        return _box(
                          24,
                          heights[i % heights.length],
                          widget.isLight
                              ? Colors.grey[400]!
                              : Colors.grey[700]!,
                          radius: 6,
                        );
                      }),
                    ),
                  ),
                  const SizedBox(height: 24),
                  // Detail rows
                  ...List.generate(
                    4,
                    (_) => Padding(
                      padding: const EdgeInsets.only(bottom: 16),
                      child: Row(
                        children: [
                          _box(40, 40, c, radius: 20),
                          const SizedBox(width: 12),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _box(120, 14, c),
                              const SizedBox(height: 6),
                              _box(80, 12, c),
                            ],
                          ),
                          const Spacer(),
                          _box(60, 14, c),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            // Floating nav bar placeholder
            Positioned(
              bottom: 24,
              left: 24,
              right: 24,
              child: Container(
                height: 84,
                decoration: BoxDecoration(
                  color: cardColor,
                  borderRadius: BorderRadius.circular(32),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: List.generate(4, (_) => _box(28, 28, c, radius: 6)),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
