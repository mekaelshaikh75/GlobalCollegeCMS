import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

import 'core/services/sb.dart';
import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await dotenv.load(fileName: ".env");

  final url  = dotenv.env['SUPABASE_URL'];
  final anon = dotenv.env['SUPABASE_ANON'];

  if (url == null || anon == null) {
    debugPrint("[ENV] Missing SUPABASE_URL or SUPABASE_ANON. Check your .env and pubspec assets.");
  } else {
    await SB.init(url: url, anonKey: anon);
  }

  runApp(const ProviderScope(child: GlobalCollegeApp()));
}

class GlobalCollegeApp extends ConsumerWidget {
  const GlobalCollegeApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider);
    return MaterialApp.router(
      title: 'Global College',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      routerConfig: router,
    );
  }
}
