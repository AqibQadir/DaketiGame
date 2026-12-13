import '../../../auth/data/guest_session_storage.dart';
import '../../../auth/presentation/controllers/guest_name_provider.dart';
import 'dart:async';
import 'package:http/http.dart' as http;
import '../../../../core/config/backend_config.dart';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../../core/routes/app_routes.dart';
import '../../../../core/widgets/game_background.dart';
import '../../../legal/data/legal_acceptance_storage.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../../tables/domain/table_match_selection.dart';

class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen> {
  Timer? _timer;
  ProviderSubscription<AuthState>? _authSubscription;
  bool _minimumDisplayElapsed = false;
  bool? _legalAccepted;
  bool _navigated = false;
  bool? _serverReachable;

  @override
  void initState() {
    super.initState();

    _authSubscription = ref.listenManual<AuthState>(
      authControllerProvider,
      (_, __) => _tryNavigate(),
      fireImmediately: true,
    );
    _loadStartupState();
    _checkConnection();
  }

  Future<void> _checkConnection() async {
    try {
      await http
          .get(Uri.parse('${BackendConfig.serverUrl}/api/levels'))
          .timeout(const Duration(seconds: 4));
      _serverReachable = true;
    } catch (_) {
      _serverReachable = false;
    }
    if (mounted) _tryNavigate();
  }

  Future<void> _loadStartupState() async {
    final accepted = await LegalAcceptanceStorage().isAccepted();
    String? guest;
    try {
      guest = await GuestSessionStorage().read();
    } catch (_) {}
    if (!mounted) return;
    ref.read(guestNameProvider.notifier).state = guest;
    if (!mounted) return;
    _legalAccepted = accepted;
    _timer = Timer(const Duration(seconds: 3), () {
      _minimumDisplayElapsed = true;
      _tryNavigate();
    });
  }

  void _tryNavigate() {
    if (!mounted ||
        _navigated ||
        !_minimumDisplayElapsed ||
        _legalAccepted == null ||
        _serverReachable == null) {
      return;
    }
    final auth = ref.read(authControllerProvider);
    final offline = _legalAccepted! && _serverReachable == false;
    // Offline practice does not depend on a restored online session.
    if (auth.isRestoring && !offline && _legalAccepted!) return;
    _navigated = true;
    final route = _legalAccepted! == false
        ? AppRoutes.terms
        : offline
            ? AppRoutes.tables
            : (auth.isAuthenticated || ref.read(guestNameProvider) != null)
                ? AppRoutes.home
                : AppRoutes.welcome;
    Navigator.pushReplacementNamed(context, route,
        arguments: offline
            ? OfflineCitySelection(
                auth.user?.name ?? ref.read(guestNameProvider) ?? 'Player')
            : null);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _authSubscription?.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: GameBackground(
        variant: 1,
        child: SafeArea(
          child: Stack(
            children: [
              Center(
                child: SvgPicture.asset(
                  'assets/images/daketi_logo_white_orange.svg',
                  width: 320,
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 25,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    GestureDetector(
                      onTap: () {
                        Navigator.pushReplacementNamed(
                          context,
                          AppRoutes.terms,
                        );
                      },
                      child: const Text(
                        'Terms & Conditions & Privacy Policy',
                        style: TextStyle(
                          color: Colors.white70,
                          fontSize: 11,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
