import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import 'benchmark.dart';

/// `--dart-define=DECODE_LOOP=<asset>` decodes that asset in a loop forever,
/// for profiling with simpleperf.
const _decodeLoop = String.fromEnvironment('DECODE_LOOP');

void main() {
  if (_decodeLoop.isNotEmpty) {
    WidgetsFlutterBinding.ensureInitialized();
    decodeLoop(_decodeLoop);
  }
  runApp(const MaterialApp(home: BenchmarkPage()));
}

class BenchmarkPage extends StatefulWidget {
  const BenchmarkPage({super.key});

  @override
  State<BenchmarkPage> createState() => _BenchmarkPageState();
}

class _BenchmarkPageState extends State<BenchmarkPage> {
  String _result = 'Tap the button to run the decode benchmark.';
  bool _running = false;

  Future<void> _run() async {
    setState(() {
      _running = true;
      _result = 'Running…';
    });
    final result = await runAll();
    debugPrint(result);
    setState(() {
      _running = false;
      _result = result;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('#177805 decode repro')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: SelectableText(
          '${kProfileMode ? '' : 'WARNING: run in --profile mode.\n\n'}$_result',
          style: const TextStyle(fontFamily: 'monospace', fontSize: 11),
        ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _running ? null : _run,
        child: const Icon(Icons.play_arrow),
      ),
    );
  }
}
