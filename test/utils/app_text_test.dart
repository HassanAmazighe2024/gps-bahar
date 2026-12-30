import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gps_bahar/utils/app_text.dart';

void main() {
  testWidgets('Arabic locale keeps Arabic text and RTL direction', (tester) async {
    TextDirection? direction;

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ar'),
        supportedLocales: const [Locale('ar'), Locale('en')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: Builder(
          builder: (context) {
            direction = Directionality.of(context);
            return Text(AppText.of(context, 'الإعدادات'));
          },
        ),
      ),
    );

    expect(find.text('الإعدادات'), findsOneWidget);
    expect(direction, TextDirection.rtl);
  });

  testWidgets('English locale translates UI text and uses LTR direction', (tester) async {
    TextDirection? direction;

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        supportedLocales: const [Locale('ar'), Locale('en')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: Builder(
          builder: (context) {
            direction = Directionality.of(context);
            return Text(AppText.of(context, 'الإعدادات'));
          },
        ),
      ),
    );

    expect(find.text('Settings'), findsOneWidget);
    expect(direction, TextDirection.ltr);
  });

  testWidgets('Tracks labels translate in English', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        supportedLocales: const [Locale('ar'), Locale('en')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: Builder(
          builder: (context) => Column(
            children: [
              Text(AppText.of(context, 'سجل المسارات')),
              Text(AppText.of(context, 'إخفاء المسار')),
            ],
          ),
        ),
      ),
    );

    expect(find.text('Track log'), findsOneWidget);
    expect(find.text('Hide track'), findsOneWidget);
  });

  testWidgets('Western digits remain unchanged in English', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        supportedLocales: const [Locale('ar'), Locale('en')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: Builder(
          builder: (context) => Text(
            AppText.of(context, 'العربية  •  123456789'),
          ),
        ),
      ),
    );

    expect(find.text('Arabic  •  123456789'), findsOneWidget);
  });
}
