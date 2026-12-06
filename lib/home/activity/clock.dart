import 'dart:async';
import 'package:flutter/material.dart';
import '../../services/theme_notifier.dart';

class ClockPage extends StatefulWidget {
  const ClockPage({super.key});

  @override
  State<ClockPage> createState() => _ClockPageState();
}

enum ClockMode { timer, stopwatch }

class _ClockPageState extends State<ClockPage> {
  ClockMode _mode = ClockMode.timer;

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
      body: Column(
        children: [
          const SizedBox(height: 16),
          // Mode Switcher
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _mode == ClockMode.timer
                  ? FilledButton(onPressed: () {}, child: const Text('Timer'))
                  : TextButton(
                    onPressed: () => setState(() => _mode = ClockMode.timer),
                    child: const Text('Timer'),
                  ),
              const SizedBox(width: 12),
              _mode == ClockMode.stopwatch
                  ? FilledButton(
                    onPressed: () {},
                    child: const Text('Stopwatch'),
                  )
                  : TextButton(
                    onPressed:
                        () => setState(() => _mode = ClockMode.stopwatch),
                    child: const Text('Stopwatch'),
                  ),
            ],
          ),
          const SizedBox(height: 40),
          Expanded(
            child:
                _mode == ClockMode.timer
                    ? const TimerView()
                    : const StopwatchView(),
          ),
        ],
      ),
    );
  }
}

class TimerView extends StatefulWidget {
  const TimerView({super.key});

  @override
  State<TimerView> createState() => _TimerViewState();
}

class _TimerViewState extends State<TimerView> {
  int _secondsRemaining = 0;
  bool _isRunning = false;
  Timer? _timer;
  final TextEditingController _minController = TextEditingController(
    text: '00',
  );
  final TextEditingController _secController = TextEditingController(
    text: '00',
  );
  bool _flashToggle = false;
  Timer? _flashTimer;

  void _toggleTimer() {
    if (_isRunning) {
      _timer?.cancel();
      _flashTimer?.cancel();
      setState(() {
        _isRunning = false;
        _flashToggle = false;
      });
      if (_secondsRemaining >= 0) {
        _minController.text = (_secondsRemaining ~/ 60).toString().padLeft(
          2,
          '0',
        );
        _secController.text = (_secondsRemaining % 60).toString().padLeft(
          2,
          '0',
        );
      }
    } else {
      // Re-parse inputs if we're >= 0 and not currently running
      if (_secondsRemaining >= 0) {
        int m = int.tryParse(_minController.text) ?? 0;
        int s = int.tryParse(_secController.text) ?? 0;
        _secondsRemaining = m * 60 + s;
      }

      setState(() => _isRunning = true);
      _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
        setState(() {
          _secondsRemaining--;
          if (_secondsRemaining < 0 && _flashTimer == null) {
            _startFlashing();
          }
        });
      });

      if (_secondsRemaining < 0 && _flashTimer == null) {
        _startFlashing();
      }
    }
  }

  void _startFlashing() {
    _flashTimer = Timer.periodic(const Duration(milliseconds: 500), (_) {
      setState(() => _flashToggle = !_flashToggle);
    });
  }

  void _reset() {
    _timer?.cancel();
    _flashTimer?.cancel();
    setState(() {
      _isRunning = false;
      _secondsRemaining = 0;
      _flashToggle = false;
      _minController.text = '00';
      _secController.text = '00';
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _flashTimer?.cancel();
    _minController.dispose();
    _secController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isLight = Theme.of(context).brightness == Brightness.light;
    final themeColor = isLight ? Colors.teal[900] : Colors.teal[100];
    final defaultColor =
        Theme.of(context).textTheme.bodyLarge?.color ??
        (isLight ? Colors.black : Colors.white);
    final timerColor =
        (_secondsRemaining < 0 && _flashToggle) ? themeColor : defaultColor;

    int absSec = _secondsRemaining.abs();
    String timeStr =
        '${_secondsRemaining < 0 ? "-" : ""}${(absSec ~/ 60).toString().padLeft(2, '0')}:${(absSec % 60).toString().padLeft(2, '0')}';

    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const SizedBox(height: 48),
        if (!_isRunning && _secondsRemaining >= 0)
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              _buildInput(_minController, timerColor),
              Padding(
                padding: const EdgeInsets.only(bottom: 8.0),
                child: Text(
                  ':',
                  style: TextStyle(
                    fontSize: 72,
                    fontWeight: FontWeight.bold,
                    color: timerColor,
                  ),
                ),
              ),
              _buildInput(_secController, timerColor),
            ],
          )
        else
          Text(
            timeStr,
            style: TextStyle(
              fontSize: 72,
              fontWeight: FontWeight.bold,
              color: timerColor,
            ),
            textAlign: TextAlign.center,
          ),
        const SizedBox(height: 64),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            IconButton.filledTonal(
              onPressed: _reset,
              icon: const Icon(Icons.refresh),
              iconSize: 32,
              style: IconButton.styleFrom(
                backgroundColor: isLight ? Colors.white : Colors.black,
                foregroundColor: isLight ? Colors.black : Colors.white,
              ),
            ),
            const SizedBox(width: 48),
            FloatingActionButton.large(
              onPressed: _toggleTimer,
              backgroundColor: themeColor,
              foregroundColor: isLight ? Colors.white : Colors.black,
              elevation: 0,
              child: Icon(_isRunning ? Icons.pause : Icons.play_arrow),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildInput(TextEditingController controller, Color? color) {
    return SizedBox(
      width: 100,
      child: TextField(
        controller: controller,
        keyboardType: TextInputType.number,
        textAlign: TextAlign.center,
        style: TextStyle(
          fontSize: 72,
          fontWeight: FontWeight.bold,
          color: color,
        ),
        decoration: const InputDecoration(
          border: InputBorder.none,
          contentPadding: EdgeInsets.zero,
          counterText: '',
        ),
        maxLength: 2,
        onChanged: (val) {
          if (val.length == 2 && controller == _minController) {
            FocusScope.of(context).nextFocus();
          }
        },
      ),
    );
  }
}

class StopwatchView extends StatefulWidget {
  const StopwatchView({super.key});

  @override
  State<StopwatchView> createState() => _StopwatchViewState();
}

class _StopwatchViewState extends State<StopwatchView> {
  final Stopwatch _stopwatch = Stopwatch();
  Timer? _timer;
  final List<String> _laps = [];

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(milliseconds: 30), (_) {
      if (_stopwatch.isRunning) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  String _format([int? msVal]) {
    final ms = msVal ?? _stopwatch.elapsedMilliseconds;
    final hundreds = (ms / 10).truncate() % 100;
    final seconds = (ms / 1000).truncate() % 60;
    final minutes = (ms / 60000).truncate() % 60;
    return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}.${hundreds.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final isLight = Theme.of(context).brightness == Brightness.light;
    final themeColor = isLight ? Colors.teal[900] : Colors.teal[100];

    return Column(
      children: [
        Expanded(
          child: ListView.builder(
            itemCount: _laps.length,
            itemBuilder: (context, index) {
              return ListTile(
                title: Text(
                  'Lap ${index + 1}',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                trailing: Text(
                  _laps[index],
                  style: const TextStyle(fontSize: 18, fontFamily: 'monospace'),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 48),
        Text(
          _format(),
          style: const TextStyle(fontSize: 72, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 64),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            IconButton.filledTonal(
              onPressed: () {
                if (_stopwatch.isRunning) {
                  setState(() {
                    _laps.add(_format());
                  });
                } else {
                  _stopwatch.reset();
                  setState(() {
                    _laps.clear();
                  });
                }
              },
              icon: Icon(_stopwatch.isRunning ? Icons.flag : Icons.refresh),
              iconSize: 32,
              style: IconButton.styleFrom(
                backgroundColor: isLight ? Colors.white : Colors.black,
                foregroundColor: isLight ? Colors.black : Colors.white,
              ),
            ),
            const SizedBox(width: 48),
            FloatingActionButton.large(
              onPressed:
                  () => setState(
                    () =>
                        _stopwatch.isRunning
                            ? _stopwatch.stop()
                            : _stopwatch.start(),
                  ),
              backgroundColor: themeColor,
              foregroundColor: isLight ? Colors.white : Colors.black,
              elevation: 0,
              child: Icon(
                _stopwatch.isRunning ? Icons.pause : Icons.play_arrow,
              ),
            ),
          ],
        ),
        const Spacer(),
      ],
    );
  }
}
