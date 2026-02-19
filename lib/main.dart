import 'package:async_provider_go/core/constants/app_constants.dart';
import 'package:async_provider_go/core/router/app_router.dart';
import 'package:async_provider_go/core/theme/app_theme.dart';
import 'package:async_provider_go/core/theme/theme.provider.dart';
import 'package:async_provider_go/features/auth/data/data_sources/auth.service.dart';
import 'package:async_provider_go/features/auth/data/data_sources/profile.service.dart';
import 'package:async_provider_go/features/auth/data/repositories/auth.repository_impl.dart';
import 'package:async_provider_go/features/auth/data/repositories/profile.repository_impl.dart';
import 'package:async_provider_go/features/auth/domain/repositories/profile.repository.dart';
import 'package:async_provider_go/features/auth/presentation/providers/auth.provider.dart';
import 'package:async_provider_go/features/auth/presentation/providers/profile.provider.dart';
import 'package:async_provider_go/features/posts/data/data_sources/post.service.dart';
import 'package:async_provider_go/features/posts/data/repositories/post.repository_impl.dart';
import 'package:async_provider_go/features/posts/domain/repositories/post.repository.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'features/posts/presentation/providers/post.provider.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Supabase.initialize(
    url: AppConstants.supabaseUrl,
    anonKey: AppConstants.supabaseAnonKey,
  );
  runApp(const MyApp());
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  late final AuthProvider _authProvider;
  late final GoRouter _router;

  @override
  void initState() {
    super.initState();
    final client = Supabase.instance.client;
    final authService = AuthService(client);
    final authRepository = AuthRepositoryImpl(authService);
    _authProvider = AuthProvider(authRepository);
    _router = buildAppRouter(_authProvider);
  }

  @override
  void dispose() {
    _authProvider.dispose();
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        // Auth — built in initState, exposed to entire widget tree
        ChangeNotifierProvider.value(value: _authProvider),

        // Theme
        ChangeNotifierProvider(create: (_) => ThemeProvider()),

        // Supabase client
        Provider<SupabaseClient>(
          create: (_) => Supabase.instance.client,
        ),

        // ── Profile DI chain ────────────────────────────────────────────────
        ProxyProvider<SupabaseClient, ProfileService>(
          update: (_, client, __) => ProfileService(client),
        ),
        ProxyProvider<ProfileService, ProfileRepository>(
          update: (_, service, __) => ProfileRepositoryImpl(service),
        ),
        ChangeNotifierProxyProvider<ProfileRepository, ProfileProvider>(
          create: (ctx) => ProfileProvider(ctx.read<ProfileRepository>()),
          update: (_, repo, previous) => previous ?? ProfileProvider(repo),
        ),

        // ── Posts DI chain ──────────────────────────────────────────────────
        Provider(create: (_) => PostService()),
        ProxyProvider<PostService, PostRepository>(
          update: (_, service, __) => PostRepositoryImpl(service),
        ),
        ChangeNotifierProxyProvider<PostRepository, PostProvider>(
          create: (ctx) => PostProvider(ctx.read<PostRepository>()),
          update: (_, repo, previous) => previous ?? PostProvider(repo),
        ),
      ],
      child: Consumer<ThemeProvider>(
        builder: (_, themeProvider, __) => MaterialApp.router(
          title: 'Production Pattern',
          theme: AppTheme.light,
          darkTheme: AppTheme.dark,
          themeMode: themeProvider.themeMode,
          routerConfig: _router,
        ),
      ),
    );
  }
}