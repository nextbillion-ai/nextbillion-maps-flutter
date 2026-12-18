import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nb_maps_flutter/nb_maps_flutter.dart';

void main() {
  testWidgets('Android maps request hybrid fallback unless explicitly disabled',
      (tester) async {
    final original = NBMap.useHybridComposition;
    addTearDown(() => NBMap.useHybridComposition = original);
    bool usesHybridFallback(MethodCall call) {
      final args = call.arguments as Map<Object?, Object?>;
      return args['hybridFallback'] == true;
    }

    final calls = <MethodCall>[];
    tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform_views, (call) async {
      calls.add(call);
      if (call.method == 'create') {
        // The engine returns null when a SurfaceView uses hybrid composition.
        return usesHybridFallback(call) ? null : 1;
      }
      return null;
    });

    Future<void> check(bool? override, bool expected) async {
      final platform = MethodChannelNbMapsGl();
      calls.clear();
      var created = 0;
      final view = platform.buildView(
          {'useHybridCompositionOverride': override}, (_) => created++, null);
      Widget frame(double height) => Directionality(
          textDirection: TextDirection.ltr,
          child: Align(child: SizedBox(height: height, child: view)));
      await tester.pumpWidget(frame(400));
      await tester.pump();
      final create = calls.singleWhere((call) => call.method == 'create');
      expect(usesHybridFallback(create), expected);
      expect(created, 1);
      if (expected) {
        await tester.pumpWidget(frame(250));
        expect(calls.where((call) => call.method == 'resize'), isEmpty);
      }
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      expect(calls.where((call) => call.method == 'dispose'), hasLength(1));
      platform.dispose();
    }

    await check(null, true);
    await check(false, false);
    NBMap.useHybridComposition = false;
    await check(null, false);
    await check(true, true);
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));
}
