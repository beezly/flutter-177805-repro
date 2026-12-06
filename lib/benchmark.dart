import 'dart:ui' as ui;

import 'package:flutter/services.dart';

const images = [
  '4000x3000_no_profile.jpg',
  '4000x3000_srgb_profile.jpg',
  '4000x3000_display_p3_profile.jpg',
  '1000x750_no_profile.jpg',
  '1000x750_srgb_profile.jpg',
  '1000x750_display_p3_profile.jpg',
  '4000x3000_no_profile.webp',
  '4000x3000_display_p3_profile.webp',
  '1000x750_no_profile.webp',
  '1000x750_display_p3_profile.webp',
];

/// Decodes each image [runs] times with `instantiateImageCodec` +
/// `getNextFrame` and returns a markdown table of median/min/max times in ms.
///
/// All variants of one size have identical JPEG scan data; only the embedded
/// ICC profile differs.
Future<String> runDecodeBenchmark({int runs = 10, int? targetWidth}) async {
  final rows = <String>[];
  for (final name in images) {
    final bytes = (await rootBundle.load('assets/$name')).buffer.asUint8List();

    Future<int> decodeOnce() async {
      final sw = Stopwatch()..start();
      final codec = await ui.instantiateImageCodec(
        bytes,
        targetWidth: targetWidth,
      );
      final frame = await codec.getNextFrame();
      sw.stop();
      frame.image.dispose();
      codec.dispose();
      return sw.elapsedMicroseconds;
    }

    await decodeOnce(); // warm-up
    final times = <int>[];
    for (var i = 0; i < runs; i++) {
      times.add(await decodeOnce());
    }
    times.sort();
    String ms(int us) => (us / 1000).toStringAsFixed(1);
    rows.add(
      '| $name | ${ms(times[times.length ~/ 2])} | ${ms(times.first)} '
      '| ${ms(times.last)} |',
    );
  }
  final title = targetWidth == null
      ? 'Full-size decode'
      : 'Decode with targetWidth: $targetWidth';
  return [
    '### $title (ms, $runs runs)',
    '',
    '| image | median | min | max |',
    '| --- | --- | --- | --- |',
    ...rows,
  ].join('\n');
}

Future<String> runAll() async {
  final full = await runDecodeBenchmark();
  final small = await runDecodeBenchmark(targetWidth: 800);
  final result = '$full\n\n$small\n';
  // Print line by line: Android's log truncates long messages.
  for (final line in result.split('\n')) {
    // ignore: avoid_print
    print(line);
  }
  return result;
}

/// Decodes [name] at full size forever, printing each decode time.
Future<void> decodeLoop(String name) async {
  final bytes = (await rootBundle.load('assets/$name')).buffer.asUint8List();
  while (true) {
    final sw = Stopwatch()..start();
    final codec = await ui.instantiateImageCodec(bytes);
    final frame = await codec.getNextFrame();
    sw.stop();
    frame.image.dispose();
    codec.dispose();
    // ignore: avoid_print
    print('decodeLoop $name: ${sw.elapsedMilliseconds} ms');
  }
}
