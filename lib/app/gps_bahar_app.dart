import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import '../models/app_settings.dart';
import '../services/account_sync_controller.dart';
import '../services/app_settings_service.dart';
import 'home_page.dart';

class GpsBaharApp extends StatefulWidget {
  const GpsBaharApp({super.key});

  @override
  State<GpsBaharApp> createState() => _GpsBaharAppState();
}

class _GpsBaharAppState extends State<GpsBaharApp> {
  late final AccountSyncController _accountController = AccountSyncController();
  late final AppSettingsController _settingsController = AppSettingsController(
    onLocalChanged: () => _accountController.markLocalDataChanged('settings'),
  );

  @override
  void initState() {
    super.initState();
    _settingsController.addListener(_onSettingsChanged);
    unawaited(_settingsController.load());
    unawaited(_accountController.initialize());
  }

  void _onSettingsChanged() => setState(() {});

  @override
  void dispose() {
    _settingsController.removeListener(_onSettingsChanged);
    _settingsController.dispose();
    _accountController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _settingsController,
      builder: (context, _) => MaterialApp(
        debugShowCheckedModeBanner: false,
        locale: Locale(
          _settingsController.settings.language == AppLanguage.arabic
              ? 'ar'
              : 'en',
        ),
        supportedLocales: const [Locale('ar'), Locale('en')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        title: 'GPS Bahar',
        theme: ThemeData(primarySwatch: Colors.teal, useMaterial3: true),
        home: HomePage(
          settingsController: _settingsController,
          accountController: _accountController,
        ),
      ),
    );
  }
}
