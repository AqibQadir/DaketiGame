import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:image/image.dart' as img;
import 'package:daketi_phase1_modular/features/auth/data/auth_rest_client.dart';
import 'package:daketi_phase1_modular/features/auth/domain/auth_user.dart';
import 'package:daketi_phase1_modular/features/auth/presentation/controllers/auth_controller.dart';
import 'package:daketi_phase1_modular/features/profile/domain/avatar_photo.dart';
import 'package:daketi_phase1_modular/features/profile/presentation/widgets/profile_photo_dialog.dart';
import 'profile_setup_gate_test.dart' show FakeAuth;

Map<String, dynamic> userJson({String? photo}) => {
      'id': 'me',
      'name': 'Member',
      'email': 'member@example.test',
      'coins': 128,
      'imageUrl': photo,
    };
AuthState signedIn({String? photo}) => AuthState(
    token: 'jwt',
    isRestoring: false,
    user: AuthUser.fromJson(userJson(photo: photo)),
    stats: const AuthStats(
        gamesPlayed: 8, totalScore: 80, cardScore: 60, bonusPoints: 20));

class PhotoPicker extends AvatarPicker {
  PhotoPicker(this.result);
  final Future<Uint8List?> result;
  @override
  Future<Uint8List?> pick() => result;
}

void main() {
  test('resizing preserves aspect ratio and encodes a small JPEG', () {
    final source =
        Uint8List.fromList(img.encodePng(img.Image(width: 1600, height: 800)));
    final result = resizeAvatar(source);
    final decoded = img.decodeJpg(result)!;
    expect(decoded.width, 512);
    expect(decoded.height, 256);
    expect(result.length, lessThan(5242880));
    expect(() => resizeAvatar(Uint8List.fromList(utf8.encode('<svg></svg>'))),
        throwsFormatException);
    expect(
        () => resizeAvatar(Uint8List.fromList(
            img.encodeGif(img.Image(width: 10, height: 10)))),
        throwsFormatException);
  });
  test('multipart uses exactly one image field and removal applies full user',
      () async {
    var uploads = 0;
    final api = AuthRestClient(
        baseUrl: 'https://example.test',
        client: MockClient((r) async {
          expect(r.headers['Authorization'], 'Bearer jwt');
          expect(r.url.path, '/api/auth/me/avatar');
          if (r.method == 'POST') {
            uploads++;
            expect(r.headers['content-type'],
                startsWith('multipart/form-data; boundary='));
            expect('name="image"'.allMatches(r.body).length, 1);
            expect(r.body, contains('filename="avatar.jpg"'));
          }
          return http.Response(
              jsonEncode({
                'success': true,
                'removed': true,
                'user': userJson(
                    photo: r.method == 'POST'
                        ? 'https://example.test/new.jpg'
                        : null)
              }),
              200);
        }));
    final uploaded =
        await api.uploadAvatar('jwt', Uint8List.fromList([1, 2, 3]));
    expect(uploaded.imageUrl, endsWith('new.jpg'));
    expect(uploaded.coins, 128);
    expect((await api.removeAvatar('jwt')).imageUrl, isNull);
    expect(uploads, 1);
    api.dispose();
  });
  test('score sources are parsed independently of the combined total', () {
    final stats = AuthStats.fromJson({
      'total_score': 505,
      'card_score': 430,
      'bonus_points': 75,
      'games_played': 12
    });
    expect(stats.totalScore, 505);
    expect(stats.cardScore, 430);
    expect(stats.bonusPoints, 75);
    expect(stats.gamesPlayed, 12);
  });
  for (final size in [const Size(844, 390), const Size(568, 320)]) {
    testWidgets('photo update and removal fits $size', (tester) async {
      await tester.binding.setSurfaceSize(size);
      addTearDown(() => tester.binding.setSurfaceSize(null));
      var uploads = 0, removes = 0;
      final api = AuthRestClient(
          baseUrl: 'https://example.test',
          client: MockClient((r) async {
            if (r.url.path.endsWith('avatar-limits')) {
              return http.Response(
                  jsonEncode({
                    'success': true,
                    'limits': {'maxBytes': 5242880, 'maxBytesLabel': '5 MB'}
                  }),
                  200);
            }
            if (r.method == 'POST') {
              uploads++;
            } else {
              removes++;
            }
            return http.Response(
                jsonEncode({
                  'success': true,
                  'user': userJson(
                      photo: r.method == 'POST'
                          ? 'https://example.test/avatar.jpg'
                          : null)
                }),
                200);
          }));
      addTearDown(api.dispose);
      final auth = FakeAuth(signedIn());
      final bytes =
          Uint8List.fromList(img.encodePng(img.Image(width: 10, height: 10)));
      await tester.pumpWidget(ProviderScope(
          overrides: [
            authControllerProvider.overrideWith((ref) => auth),
            authRestClientProvider.overrideWithValue(api),
            avatarPickerProvider
                .overrideWithValue(PhotoPicker(Future.value(bytes))),
            avatarPrepareProvider
                .overrideWithValue((b) async => resizeAvatar(b)),
          ],
          child: MaterialApp(
              home: Builder(
                  builder: (context) => Scaffold(
                      body: TextButton(
                          onPressed: () => showProfilePhotoDialog(context),
                          child: const Text('Photo')))))));
      await tester.tap(find.text('Photo'));
      await tester.pumpAndSettle();
      expect(find.textContaining('5 MB'), findsOneWidget);
      await tester.tap(find.text('Choose photo'));
      await tester.pumpAndSettle();
      expect(uploads, 1);
      expect(find.text('Profile photo'), findsNothing);
      expect(auth.state.stats.totalScore, 80);
      expect(auth.state.user!.coins, 128);
      expect(tester.takeException(), isNull);
      // A photo from an obsolete session cannot overwrite the current account.
      expect(auth.applyUserForToken('old-jwt', AuthUser.fromJson(userJson())),
          isFalse);
      await tester.tap(find.text('Photo'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Remove photo'));
      await tester.pumpAndSettle();
      expect(auth.state.user!.imageUrl, isNull);
      expect(removes, 1);
      await tester.pumpWidget(const SizedBox());
    });
  }
  testWidgets('signing out during photo selection prevents upload',
      (tester) async {
    final pending = Completer<Uint8List?>();
    var uploads = 0;
    final api = AuthRestClient(
        baseUrl: 'https://example.test',
        client: MockClient((r) async {
          if (r.method == 'POST') uploads++;
          return http.Response(
              jsonEncode({
                'success': true,
                'limits': {'maxBytes': 5242880, 'maxBytesLabel': '5 MB'}
              }),
              200);
        }));
    addTearDown(api.dispose);
    final auth = FakeAuth(signedIn());
    await tester.pumpWidget(ProviderScope(overrides: [
      authControllerProvider.overrideWith((ref) => auth),
      authRestClientProvider.overrideWithValue(api),
      avatarPickerProvider.overrideWithValue(PhotoPicker(pending.future)),
    ], child: const MaterialApp(home: ProfilePhotoDialog())));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Choose photo'));
    await tester.pump();
    auth.state = const AuthState(isRestoring: false);
    pending.complete(Uint8List.fromList([1, 2, 3]));
    await tester.pumpAndSettle();
    expect(uploads, 0);
    expect(auth.state.user, isNull);
    await tester.pumpWidget(const SizedBox());
  });
}
