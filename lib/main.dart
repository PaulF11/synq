import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'screens/synq_app.dart';
import 'state/synq_state.dart';

export 'screens/synq_app.dart';

void main() {
  runZonedGuarded(
    () {
      WidgetsFlutterBinding.ensureInitialized();
      ErrorWidget.builder = (_) => const Material(
            child: Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'SYNQ could not display this screen. Please restart the app.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 16),
                ),
              ),
            ),
          );
      runApp(
        ChangeNotifierProvider(
          create: (_) => SynqState(),
          child: const SynqApp(),
        ),
      );
    },
    (error, stack) {
      FlutterError.reportError(FlutterErrorDetails(
        exception: error,
        stack: stack,
        library: 'SYNQ startup',
      ));
    },
  );
}
