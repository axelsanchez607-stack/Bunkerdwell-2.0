import 'package:flutter/material.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'config.dart';
import 'data/repository.dart';
import 'data/supabase_repository.dart';
import 'models/models.dart';
import 'screens/explore_screen.dart';
import 'screens/other_screens.dart';
import 'screens/welcome_screen.dart';
import 'theme.dart';
import 'widgets/bunker_logo.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('es_MX');
  // Backend: si Axel ya pegó URL + anon key en lib/config.dart, la app
  // usa Supabase (cuentas y datos reales compartidos). Si están
  // vacíos, modo local como hasta hoy. Ver README §16.
  final BunkerdwellRepository repo;
  if (isSupabaseConfigured) {
    await Supabase.initialize(url: supabaseUrl, anonKey: supabaseAnonKey);
    repo = SupabaseRepository();
  } else {
    repo = LocalRepository();
  }
  await repo.load();
  runApp(BunkerdwellApp(repo: repo));
}

class BunkerdwellApp extends StatelessWidget {
  final BunkerdwellRepository repo;
  const BunkerdwellApp({super.key, required this.repo});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Bunkerdwell',
      debugShowCheckedModeBanner: false,
      theme: bunkerTheme(),
      home: HomeShell(repo: repo),
    );
  }
}

class HomeShell extends StatefulWidget {
  final BunkerdwellRepository repo;
  const HomeShell({super.key, required this.repo});
  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;
  bool _entered = false; // ya pasó la bienvenida en esta sesión
  AccountType? _profileInitialType;

  @override
  void initState() {
    super.initState();
    widget.repo.addListener(_refresh);
  }

  @override
  void dispose() {
    widget.repo.removeListener(_refresh);
    super.dispose();
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    // Primera vez sin sesión: bienvenida premium con logo y acceso
    // Google/Apple/correo, o explorar sin cuenta. Con sesión (o si ya
    // vio la bienvenida) entra directo.
    if (!_entered && widget.repo.user == null && !widget.repo.welcomeSeen) {
      return WelcomeScreen(
        repo: widget.repo,
        onExplore: () async {
          await widget.repo.markWelcomeSeen();
          if (mounted) setState(() => _entered = true);
        },
      );
    }
    final isAdmin = widget.repo.user?.isAdmin ?? false;
    final screens = <Widget>[
      ExploreScreen(
        repo: widget.repo,
        onSell: () => setState(() => _index = 2),
        onAgency: () => setState(() {
          _profileInitialType = AccountType.inmobiliaria;
          _index = 4;
        }),
      ),
      FavoritesScreen(repo: widget.repo),
      SellScreen(repo: widget.repo),
      AppointmentsScreen(repo: widget.repo),
      ProfileScreen(
        key: ValueKey('profile-$_profileInitialType'),
        repo: widget.repo,
        initialAccountType: _profileInitialType,
      ),
      if (isAdmin) AdminScreen(repo: widget.repo),
    ];
    if (_index >= screens.length) _index = 0;
    return Scaffold(
      appBar: AppBar(title: const BunkerWordmark()),
      body: AnimatedSwitcher(
        duration: const Duration(milliseconds: 380),
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeIn,
        transitionBuilder: (child, animation) => FadeTransition(
          opacity: animation,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, 0.025),
              end: Offset.zero,
            ).animate(animation),
            child: child,
          ),
        ),
        child: KeyedSubtree(key: ValueKey(_index), child: screens[_index]),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: [
          const NavigationDestination(icon: Icon(Icons.search), label: 'Explorar'),
          const NavigationDestination(icon: Icon(Icons.favorite_border), label: 'Favoritos'),
          const NavigationDestination(icon: Icon(Icons.sell_outlined), label: 'Vender'),
          const NavigationDestination(icon: Icon(Icons.calendar_month_outlined), label: 'Citas'),
          const NavigationDestination(icon: Icon(Icons.person_outline), label: 'Perfil'),
          if (isAdmin)
            const NavigationDestination(
                icon: Icon(Icons.admin_panel_settings_outlined), label: 'Panel'),
        ],
      ),
    );
  }
}
