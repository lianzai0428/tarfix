import 'package:supabase_flutter/supabase_flutter.dart';

class SupabaseConfig {
  static Future<void> initialize() async {
    await Supabase.initialize(
      url: 'https://vjziwxrvmnrrjvgkzpeq.supabase.co',
      publishableKey: const String.fromEnvironment('SUPABASE_KEY'),
    );
  }

  static SupabaseClient get client =>
      Supabase.instance.client;
}