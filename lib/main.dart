import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'screens/home_screen.dart';
import 'services/board_store.dart';
import 'services/stats_service.dart';
import 'services/tts_service.dart';
import 'state/app_state.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // 데스크톱에서는 sqflite 대신 FFI 구현을 쓴다.
  if (!kIsWeb && (Platform.isWindows || Platform.isLinux)) {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  }

  final store = BoardStore();
  final board = await store.load();
  final tts = TtsService();
  // TTS 초기화가 느리거나 실패해도 화면은 먼저 띄운다.
  unawaited(tts.init(board.settings));

  runApp(
    ChangeNotifierProvider(
      create: (_) => AppState(
        store: store,
        tts: tts,
        stats: StatsService(),
        board: board,
      ),
      child: const AacApp(),
    ),
  );
}

class AacApp extends StatelessWidget {
  const AacApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '소담 AAC',
      debugShowCheckedModeBanner: false,
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [Locale('ko'), Locale('en')],
      locale: const Locale('ko'),
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF4CAF50)),
        useMaterial3: true,
      ),
      home: const HomeScreen(),
    );
  }
}
