import 'package:supabase_flutter/supabase_flutter.dart';

class SupabaseConfig {
  static Future<void> initialize() async {
    await Supabase.initialize(
      url: 'https://vjziwxrvmnrrjvgkzpeq.supabase.co',
      publishableKey: 'sb_publishable_glZmrWCx3W80Tz_ylqSQUw_OvasoMM9',
    );
  }

  static SupabaseClient get client =>
      Supabase.instance.client;
}