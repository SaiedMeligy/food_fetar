import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:app_links/app_links.dart';
import 'package:food_aplication/features/group_order/data/repositories/group_order_repo.dart';
import 'package:food_aplication/features/group_order/logic/group_order_cubit.dart';
import 'package:food_aplication/features/group_order/ui/views/group_order_dashboard.dart';
import 'package:food_aplication/features/group_order/ui/views/members_management_view.dart';
import 'package:food_aplication/features/auth/data/repositories/auth_repo.dart';
import 'package:food_aplication/features/auth/logic/auth_cubit.dart';
import 'package:food_aplication/features/auth/ui/views/login_view.dart';
import 'package:food_aplication/core/networking/api_service.dart';
import 'package:food_aplication/core/networking/dio_factory.dart';
import 'dart:async';

final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  final sharedPreferences = await SharedPreferences.getInstance();
  final dio = DioFactory.getDio();
  final apiService = ApiService(dio);

  runApp(MyApp(
    sharedPreferences: sharedPreferences,
    apiService: apiService,
  ));
}

class MyApp extends StatefulWidget {
  final SharedPreferences sharedPreferences;
  final ApiService apiService;
  
  const MyApp({
    super.key, 
    required this.sharedPreferences,
    required this.apiService,
  });

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  late final AppLinks _appLinks;
  StreamSubscription<Uri>? _linkSubscription;

  @override
  void initState() {
    super.initState();
    _initDeepLinks();
  }

  void _initDeepLinks() async {
    _appLinks = AppLinks();

    final initialUri = await _appLinks.getInitialLink();
    if (initialUri != null) {
      _handleDeepLink(initialUri);
    }

    _linkSubscription = _appLinks.uriLinkStream.listen((uri) {
      _handleDeepLink(uri);
    });
  }

  void _handleDeepLink(Uri uri) {
    final orderId = uri.queryParameters['id'];
    if (orderId != null) {
      Timer(const Duration(milliseconds: 500), () {
        final context = navigatorKey.currentContext;
        if (context != null) {
          context.read<GroupOrderCubit>().loadOrder(orderId: orderId);
          navigatorKey.currentState?.push(
            MaterialPageRoute(builder: (_) => const MembersManagementView())
          );
        }
      });
    }
  }

  @override
  void dispose() {
    _linkSubscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiRepositoryProvider(
      providers: [
        RepositoryProvider(create: (_) => AuthRepo(widget.apiService, widget.sharedPreferences)),
        RepositoryProvider(create: (_) => GroupOrderRepo(widget.apiService, widget.sharedPreferences)),
      ],
      child: MultiBlocProvider(
        providers: [
          BlocProvider(
            create: (context) => AuthCubit(context.read<AuthRepo>()),
          ),
          BlocProvider(
            create: (context) => GroupOrderCubit(
              context.read<GroupOrderRepo>(),
              widget.sharedPreferences,
            )..loadOrder(),
          ),
        ],
        child: MaterialApp(
          title: 'Food App',
          navigatorKey: navigatorKey,
          debugShowCheckedModeBanner: false,
          theme: ThemeData(
            colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFFFF6D00)),
            useMaterial3: true,
            scaffoldBackgroundColor: const Color(0xFF1E1E1E),
          ),
          builder: (context, child) {
            return BlocListener<AuthCubit, AuthState>(
              listener: (context, state) {
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (state is Unauthenticated) {
                    navigatorKey.currentState?.pushAndRemoveUntil(
                      MaterialPageRoute(builder: (_) => const LoginView()),
                      (route) => false,
                    );
                  } else if (state is Authenticated) {
                    // Only auto-navigate to dashboard if we are at login or root
                    // to avoid interrupting deep links or existing flows
                    final currentRoute = ModalRoute.of(navigatorKey.currentContext!)?.settings.name;
                    if (currentRoute == null || currentRoute == '/') {
                       navigatorKey.currentState?.pushAndRemoveUntil(
                        MaterialPageRoute(builder: (_) => GroupOrderDashboard()),
                        (route) => false,
                      );
                    }
                  }
                });
              },
              child: Directionality(
                textDirection: TextDirection.rtl,
                child: child!,
              ),
            );
          },
          home: BlocBuilder<AuthCubit, AuthState>(
            builder: (context, state) {
              if (state is Authenticated) {
                return GroupOrderDashboard();
              } else if (state is Unauthenticated || state is AuthError) {
                return const LoginView();
              }
              return const Scaffold(
                backgroundColor: Color(0xFF1E1E1E),
                body: Center(child: CircularProgressIndicator(color: Color(0xFFFF6D00))),
              );
            },
          ),
        ),
      ),
    );
  }
}
