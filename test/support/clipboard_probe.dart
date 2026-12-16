import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Records what actually reaches the platform clipboard — the value, not
/// that "a copy happened" (test-quality §2: a test that only taps the button
/// passes when the wrong field is copied).
class ClipboardProbe {
  ClipboardProbe(WidgetTester tester) {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (MethodCall call) async {
        if (call.method == 'Clipboard.setData') {
          copied.add((call.arguments as Map)['text'] as String);
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
  }

  final List<String> copied = [];
}
