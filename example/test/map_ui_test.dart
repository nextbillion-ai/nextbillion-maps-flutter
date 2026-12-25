import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nb_maps_flutter/nb_maps_flutter.dart';
import 'package:nb_maps_flutter_example/map_ui.dart';

class _MapPlatform extends MethodChannelNbMapsGl {
  late OnPlatformViewCreatedCallback createView;

  @override
  Widget buildView(
      Map<String, dynamic> creationParams,
      OnPlatformViewCreatedCallback onPlatformViewCreated,
      Set<Factory<OneSequenceGestureRecognizer>>? gestureRecognizers) {
    createView = onPlatformViewCreated;
    return const SizedBox();
  }
}

void main() {
  testWidgets('map controls appear as soon as the map is ready',
      (tester) async {
    final original = NbMapsGlPlatform.createInstance;
    final platform = _MapPlatform();
    NbMapsGlPlatform.createInstance = () => platform;
    const channel = MethodChannel('plugins.flutter.io/nbmaps_maps_42');
    final messenger = tester.binding.defaultBinaryMessenger;
    final calls = <String>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call.method);
      return null;
    });
    addTearDown(() {
      messenger.setMockMethodCallHandler(channel, null);
      NbMapsGlPlatform.createInstance = original;
    });

    await tester
        .pumpWidget(const MaterialApp(home: Scaffold(body: MapUiPage())));
    expect(find.text('(Camera idle)'), findsNothing);
    platform.createView(42);
    await tester.pumpAndSettle();
    expect(find.text('(Camera idle)'), findsOneWidget);
    expect(calls, ['map#waitForMap']);

    await tester.pumpWidget(const SizedBox.shrink());
    expect(tester.takeException(), isNull);
  });
}
