// ignore_for_file: depend_on_referenced_packages

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/theme_cubit.dart';
import 'features/auth/data/repositories/auth_repository.dart';
import 'features/auth/bloc/auth_bloc.dart';
import 'features/auth/bloc/auth_event.dart';
import 'features/auth/ui/auth_wrapper.dart';
import 'features/wallet/data/repositories/wallet_repository.dart';
import 'features/wallet/bloc/wallet_bloc.dart';
import 'features/wallet/bloc/wallet_event.dart';
import 'features/payment/data/repositories/payment_repository.dart';
import 'dart:io';
import 'core/network/api_client.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_stripe/flutter_stripe.dart';

Future<void> _initAppServices() async {
  try {
    await dotenv.load(fileName: '.env');
    debugPrint('🚀 dotenv loaded successfully');
  } catch (e) {
    debugPrint('⚠️ Failed to load .env: $e');
  }

  // Check backend connectivity
  try {
    final url = ApiClient.baseUrl;
    debugPrint('📡 Checking backend connectivity at: $url');
    final client = HttpClient();
    client.connectionTimeout = const Duration(seconds: 4);
    final request = await client.getUrl(Uri.parse(url));
    final response = await request.close();
    debugPrint('✅ Backend connection successful! Status: ${response.statusCode}');
  } catch (e) {
    debugPrint('❌ Backend connection failed: $e');
  }

  try {
    final key = dotenv.env['STRIPE_PUBLISHABLE_KEY']?.trim();
    if (key != null && key.isNotEmpty) {
      Stripe.publishableKey = key;
      await Stripe.instance.applySettings();
      debugPrint('✅ Stripe initialized successfully');
    } else {
      debugPrint('⚠️ STRIPE_PUBLISHABLE_KEY missing in .env; Stripe payments disabled');
    }
  } catch (e) {
    debugPrint('❌ Stripe initialization failed: $e');
  }
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
  await _initAppServices();

  // Load saved theme before showing the app
  final themeCubit = ThemeCubit();
  await themeCubit.load();


  runApp(MyApp(themeCubit: themeCubit));
}


class MyApp extends StatelessWidget {
  final ThemeCubit themeCubit;
  const MyApp({super.key, required this.themeCubit});

  @override
  Widget build(BuildContext context) {
    return MultiRepositoryProvider(
      providers: [
        RepositoryProvider<AuthRepository>(
          create: (context) => AuthRepository(),
        ),
        RepositoryProvider<WalletRepository>(
          create: (context) => WalletRepository(),
        ),
        RepositoryProvider<PaymentRepository>(
          create: (context) => PaymentRepository(),
        ),
      ],
      child: MultiBlocProvider(
        providers: [
          BlocProvider<ThemeCubit>.value(value: themeCubit),
          BlocProvider<AuthBloc>(
            create: (context) => AuthBloc(
              authRepository: RepositoryProvider.of<AuthRepository>(context),
            )..add(const AppStarted()),
          ),
          BlocProvider<WalletBloc>(
            create: (context) => WalletBloc(
              walletRepository: RepositoryProvider.of<WalletRepository>(context),
            )..add(const LoadWalletRequested()),
          ),
        ],
        child: BlocBuilder<ThemeCubit, bool>(
          builder: (context, isDark) {
            return MaterialApp(
              title: 'Smart Transit Passenger',
              debugShowCheckedModeBanner: false,
              theme: AppTheme.lightTheme,
              darkTheme: AppTheme.darkTheme,
              themeMode: isDark ? ThemeMode.dark : ThemeMode.light,
              home: const AuthWrapper(),
            );
          },
        ),
      ),
    );
  }
}
