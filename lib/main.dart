import 'package:flutter/material.dart';
import 'screens/home_screen.dart';

const _brand = Color(0xFF4F63D9);
const _canvas = Color(0xFFF4F6FA);
const _ink = Color(0xFF19233D);

void main() => runApp(const NearbyPlacesApp());

class NearbyPlacesApp extends StatelessWidget {
  const NearbyPlacesApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Near Me',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: _brand,
          primary: _brand,
          secondary: const Color(0xFF278A79),
          tertiary: const Color(0xFFFF765F),
          surface: Colors.white,
        ),
        scaffoldBackgroundColor: _canvas,
        appBarTheme: const AppBarTheme(
          backgroundColor: _canvas,
          foregroundColor: _ink,
          toolbarHeight: 72,
          surfaceTintColor: Colors.transparent,
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            backgroundColor: _brand,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
            foregroundColor: _ink,
            side: const BorderSide(color: Color(0xFFDCE1EE)),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
        ),
        sliderTheme: const SliderThemeData(
          activeTrackColor: _brand,
          thumbColor: _brand,
          overlayColor: Color(0x224F63D9),
          inactiveTrackColor: Color(0xFFDCE1EE),
        ),
      ),
      home: const HomeScreen(),
    );
  }
}
