import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';

import 'brand/opening.dart';
import 'listening/listening_controller.dart';
import 'listening/listening_screen.dart';

class PassingPlacesApp extends StatefulWidget {
  const PassingPlacesApp({
    required this.controller,
    this.showOpening = false,
    this.speechLabBuilder,
    this.locationLabBuilder,
    this.mapTileProvider,
    super.key,
  });

  final ListeningController controller;

  /// Play the opening over the app on this cold start. The real app does;
  /// tests of everything else start on the app itself.
  final bool showOpening;
  final WidgetBuilder? speechLabBuilder;
  final WidgetBuilder? locationLabBuilder;
  final TileProvider? mapTileProvider;

  @override
  State<PassingPlacesApp> createState() => _PassingPlacesAppState();
}

class _PassingPlacesAppState extends State<PassingPlacesApp> {
  late bool _opening = widget.showOpening;

  @override
  Widget build(BuildContext context) {
    final listening = ListeningScreen(
      controller: widget.controller,
      speechLabBuilder: widget.speechLabBuilder,
      locationLabBuilder: widget.locationLabBuilder,
      mapTileProvider: widget.mapTileProvider,
    );
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Passing Places',
      theme: _theme,
      // Over everything, so the app builds underneath while it plays and is
      // there, whole, when it lifts away.
      builder: (context, child) => Stack(
        fit: StackFit.expand,
        children: [
          ?child,
          if (_opening)
            Opening(
              holdFirstFrame: true,
              onDone: () => setState(() => _opening = false),
            ),
        ],
      ),
      home: listening,
    );
  }
}

final ThemeData _theme = ThemeData(
  brightness: Brightness.dark,
  scaffoldBackgroundColor: const Color(0xff151412),
  colorScheme: const ColorScheme.dark(
    primary: Color(0xff8ab9a8),
    onPrimary: Color(0xff151412),
    surface: Color(0xff1d1b18),
    onSurface: Color(0xffece7dd),
    error: Color(0xffdd9673),
  ),
  textTheme: const TextTheme(
    displaySmall: TextStyle(
      color: Color(0xffece7dd),
      fontFamily: 'Georgia',
      fontSize: 38,
      fontWeight: FontWeight.w600,
      height: 1.08,
    ),
    headlineSmall: TextStyle(
      color: Color(0xffece7dd),
      fontFamily: 'Georgia',
      fontSize: 26,
      fontWeight: FontWeight.w600,
      height: 1.15,
    ),
    bodyLarge: TextStyle(color: Color(0xffece7dd), fontSize: 20, height: 1.45),
    bodyMedium: TextStyle(color: Color(0xffaaa294), fontSize: 16, height: 1.4),
    labelLarge: TextStyle(
      fontSize: 20,
      fontWeight: FontWeight.w700,
      letterSpacing: 0.3,
    ),
  ),
  filledButtonTheme: FilledButtonThemeData(
    style: FilledButton.styleFrom(
      minimumSize: const Size.fromHeight(64),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
    ),
  ),
  dividerColor: const Color(0xff37332d),
  useMaterial3: true,
);
