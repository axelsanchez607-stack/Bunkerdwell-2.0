import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../data/repository.dart';
import '../theme.dart';
import '../widgets/bunker_logo.dart';
import '../widgets/premium.dart';
import 'other_screens.dart';

/// Pantalla inicial premium (primera vez, sin sesión): logo oficial
/// de bunkerdwell.com dorado sobre negro y acceso con Google / Apple /
/// correo, como las apps actuales. "Explorar sin cuenta" mantiene la
/// navegación libre:
/// registrarse solo se pide al publicar, guardar favorito, agendar
/// cita o contactar.
class WelcomeScreen extends StatelessWidget {
  final BunkerdwellRepository repo;

  /// Entra a Explorar sin cuenta (y ya no vuelve a mostrar la bienvenida).
  final VoidCallback onExplore;
  const WelcomeScreen({super.key, required this.repo, required this.onExplore});

  /// Google/Apple vía Supabase OAuth (README §16). Sin backend
  /// conectado, el repositorio local devuelve el aviso de siempre.
  Future<void> _social(BuildContext context, String provider) async {
    final error = await repo.signInWithOAuth(provider.toLowerCase());
    if (error != null && context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error)));
    }
  }

  Future<void> _email(BuildContext context) async {
    await Navigator.of(context).push(PremiumPageRoute(
      builder: (_) => Scaffold(
        appBar: AppBar(title: const Text('TU CUENTA')),
        body: ProfileScreen(
          repo: repo,
          reason: 'Crea tu cuenta o inicia sesión para continuar.',
          onAuthenticated: () => Navigator.of(context).pop(),
        ),
      ),
    ));
    // Si creó cuenta, entra directo a la app.
    if (repo.user != null) onExplore();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: BunkerColors.black,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Spacer(flex: 2),
              FadeSlideIn(
                child: Column(children: [
                  // Logo oficial de bunkerdwell.com, dorado sobre negro.
                  const BunkerLogo(size: 84),
                  const SizedBox(height: 26),
                  Text(
                    'Inmuebles selectos en las mejores zonas.\nCompra, vende y agenda tu cita.',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.cormorantGaramond(
                        fontSize: 21,
                        height: 1.3,
                        color: BunkerColors.cream.withOpacity(0.85)),
                  ),
                ]),
              ),
              const Spacer(flex: 3),
              FadeSlideIn(
                index: 1,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    PressScale(
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: BunkerColors.black,
                          padding: const EdgeInsets.symmetric(vertical: 15),
                        ),
                        onPressed: () => _social(context, 'Google'),
                        icon: const Icon(Icons.g_mobiledata, size: 28),
                        label: const Text('CONTINUAR CON GOOGLE'),
                      ),
                    ),
                    const SizedBox(height: 12),
                    PressScale(
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: BunkerColors.black,
                          foregroundColor: Colors.white,
                          side: const BorderSide(
                              color: BunkerColors.gold, width: 1.2),
                          padding: const EdgeInsets.symmetric(vertical: 15),
                        ),
                        onPressed: () => _social(context, 'Apple'),
                        icon: const Icon(Icons.apple),
                        label: const Text('CONTINUAR CON APPLE'),
                      ),
                    ),
                    const SizedBox(height: 12),
                    PressScale(
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 15),
                        ),
                        onPressed: () => _email(context),
                        icon: const Icon(Icons.mail_outline),
                        label: const Text('CONTINUAR CON CORREO'),
                      ),
                    ),
                    const SizedBox(height: 18),
                    TextButton(
                      onPressed: onExplore,
                      child: const Text(
                        'Explorar sin cuenta',
                        style: TextStyle(
                            color: BunkerColors.gold,
                            fontSize: 16,
                            fontWeight: FontWeight.w600),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Al continuar aceptas los términos y el aviso de privacidad de Bunkerdwell.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          color: BunkerColors.cream.withOpacity(0.55),
                          fontSize: 12),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
