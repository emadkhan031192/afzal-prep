import 'package:flutter/material.dart';

import 'data_repository.dart';
import 'models.dart';
import 'home_screen.dart';
import 'prep_controller.dart';
import 'theme.dart';
import 'widgets.dart';

class AfzalPrepApp extends StatelessWidget {
  const AfzalPrepApp({super.key, this.controller});

  /// Injectable for widget tests.
  final PrepController? controller;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Afzal Academy',
      debugShowCheckedModeBanner: false,
      theme: prepTheme(),
      home: controller == null
          ? const _PrepBootstrap()
          : _PrepRoot(controller: controller!),
    );
  }
}

class _PrepBootstrap extends StatefulWidget {
  const _PrepBootstrap();

  @override
  State<_PrepBootstrap> createState() => _PrepBootstrapState();
}

class _PrepBootstrapState extends State<_PrepBootstrap> {
  late final Future<PrepController> future;

  @override
  void initState() {
    super.initState();
    future = _load();
  }

  Future<PrepController> _load() async {
    final data = await const PrepDataRepository().load();
    final controller = await PrepController.load(
      data: data,
      store: SharedPreferencesPrepStore(),
    );
    await controller.restoreDownloadedPacks();
    // No network on launch: only previously cached pins/syllabus are
    // applied. Remote refresh happens only on explicit user action
    // (content-pack download), matching the privacy policy.
    controller.loadCachedRemoteConfig();
    return controller;
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<PrepController>(
      future: future,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Scaffold(
            body: EmptyState(
              icon: Icons.error_outline,
              title: 'Could not load Prep data',
              message: '${snapshot.error}',
            ),
          );
        }
        if (!snapshot.hasData) {
          return const Scaffold(
            body: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircularProgressIndicator(color: PrepColors.green),
                  SizedBox(height: 16),
                  Text(
                    'Afzal Academy',
                    style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900),
                  ),
                  Text(
                    'Loading…',
                    style: TextStyle(color: PrepColors.muted),
                  ),
                ],
              ),
            ),
          );
        }
        return _PrepRoot(controller: snapshot.data!);
      },
    );
  }
}

class _PrepRoot extends StatelessWidget {
  const _PrepRoot({required this.controller});

  final PrepController controller;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final media = MediaQuery.of(context);
        return Directionality(
          textDirection: controller.language.isUrdu
              ? TextDirection.rtl
              : TextDirection.ltr,
          child: MediaQuery(
            data: media.copyWith(
              textScaler: TextScaler.linear(controller.textSize.scale),
            ),
            child: PrepShell(controller: controller),
          ),
        );
      },
    );
  }
}
