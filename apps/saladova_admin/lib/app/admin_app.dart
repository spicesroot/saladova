import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:saladova_design_system/saladova_design_system.dart';
import '../core/auth/admin_session_controller.dart';
import 'admin_router.dart';

class SaladovaAdminApp extends StatefulWidget {
  final AdminSessionController? sessionController;
  final bool skipSessionBootstrap;

  const SaladovaAdminApp({
    super.key,
    this.sessionController,
    this.skipSessionBootstrap = false,
  });

  @override
  State<SaladovaAdminApp> createState() => _SaladovaAdminAppState();
}

class _SaladovaAdminAppState extends State<SaladovaAdminApp> {
  late final AdminSessionController _session;
  late final bool _ownsSession;
  late final ValueNotifier<int> _refreshTrigger;
  late final GoRouter _router;

  @override
  void initState() {
    super.initState();
    _ownsSession = widget.sessionController == null;
    _session = widget.sessionController ?? AdminSessionController();
    _refreshTrigger = ValueNotifier<int>(0);
    _router = buildAdminRouter(
      session: _session,
      refreshTrigger: _refreshTrigger,
    );
    _session.bootstrap(skipStorage: widget.skipSessionBootstrap);
  }

  @override
  void dispose() {
    _router.dispose();
    _refreshTrigger.dispose();
    if (_ownsSession) {
      _session.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'SALADOVA — Unified Operations Admin',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      routerConfig: _router,
    );
  }
}
