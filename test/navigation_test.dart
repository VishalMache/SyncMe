import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:syncmeup/core/router/app_router.dart';
import 'package:syncmeup/core/services/deep_link_service.dart';

void main() {
  testWidgets('openFromHome leaves only Home below the page', (tester) async {
    final router = GoRouter(
      initialLocation: '/lobby',
      redirect: (_, _) => null,
      routes: [
        for (final path in ['/home', '/lobby', '/map', '/history'])
          GoRoute(path: path, builder: (_, _) => Text(path)),
      ],
    );
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    router.push('/map');
    await tester.pumpAndSettle();
    tester.element(find.text('/map')).openFromHome('/history');
    await tester.pumpAndSettle();
    expect(find.text('/history'), findsOneWidget);
    expect(router.routerDelegate.currentConfiguration.last.matchedLocation,
        '/history');
    router.pop();
    await tester.pumpAndSettle();
    expect(find.text('/home'), findsOneWidget);
    expect(router.canPop(), isFalse);
  });

  test('only well-formed invite links are accepted', () {
    (String, String)? parse(String link) =>
        DeepLinkService.parseInvite(Uri.parse(link));
    expect(parse('com.syncup.app://join/room/abc123'), ('room', 'ABC123'));
    expect(parse('https://syncup.app/join/group/ABC123'), ('group', 'ABC123'));
    expect(parse('com.syncup.app://login-callback/?code=1'), isNull);
    expect(parse('https://evil.example/join/group/ABC123'), isNull);
    expect(parse('com.syncup.app://join/room/..%2Fx'), isNull);
  });
}
