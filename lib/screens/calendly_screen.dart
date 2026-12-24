import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';
import '../config.dart';
import '../data/repository.dart';
import '../models/models.dart';
import '../theme.dart';
import '../widgets/bunker_logo.dart';

/// Resultado de la pantalla de Calendly.
enum CalendlyResult {
  /// El cliente cerró Calendly (haya agendado o no; Calendly manda
  /// su propio correo de confirmación y sincroniza el calendario).
  closed,

  /// El cliente prefirió el flujo interno de la app (modalidad
  /// Zoom/presencial + fecha/hora), o Calendly no cargó.
  useInternalFlow,
}

/// Agenda tu cita con Calendly, dentro de la app.
///
/// Se abre tras la compuerta de cuenta, con nombre y correo del
/// usuario registrado ya prellenados. Calendly muestra la
/// disponibilidad real de Axel, el cliente elige día, hora y
/// modalidad (presencial o virtual), y Calendly envía la
/// confirmación por correo y sincroniza calendarios.
///
/// Si Calendly no carga o el cliente prefiere no salir del flujo de
/// la app, "Prefiero agendar aquí" regresa [CalendlyResult.useInternalFlow]
/// y la ficha continúa con el agendado interno de siempre.
class CalendlyScreen extends StatefulWidget {
  final BunkerdwellRepository repo;
  final Property property;
  const CalendlyScreen({super.key, required this.repo, required this.property});

  @override
  State<CalendlyScreen> createState() => _CalendlyScreenState();
}

class _CalendlyScreenState extends State<CalendlyScreen> {
  late final WebViewController _controller;
  late final Uri _uri;
  bool _loading = true;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    final user = widget.repo.user;
    _uri = calendlyUri(
      widget.repo.calendlyUrl,
      name: user?.name,
      email: user?.email,
      propertyTitle: widget.property.title,
    );
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(BunkerColors.cream)
      ..setNavigationDelegate(NavigationDelegate(
        onPageStarted: (_) {
          if (mounted) setState(() => _loading = true);
        },
        onPageFinished: (_) {
          if (mounted) setState(() => _loading = false);
        },
        onWebResourceError: (error) {
          // Solo errores de la página principal cuentan como fallo;
          // recursos secundarios de Calendly pueden fallar sin romper.
          if (error.isForMainFrame == true && mounted) {
            setState(() {
              _failed = true;
              _loading = false;
            });
          }
        },
      ))
      ..loadRequest(_uri);
  }

  Future<void> _retry() async {
    setState(() {
      _failed = false;
      _loading = true;
    });
    await _controller.loadRequest(_uri);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: BunkerColors.black,
      appBar: AppBar(
        backgroundColor: BunkerColors.black,
        foregroundColor: BunkerColors.cream,
        title: const BunkerWordmark(logoSize: 30),
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.close),
          tooltip: 'Cerrar',
          onPressed: () => Navigator.pop(context, CalendlyResult.closed),
        ),
      ),
      body: Column(children: [
        Container(
          width: double.infinity,
          color: BunkerColors.black,
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 14),
          child: Column(children: [
            const Text('Agenda tu cita',
                style: TextStyle(
                    color: BunkerColors.cream,
                    fontSize: 20,
                    fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text(
              widget.property.title,
              textAlign: TextAlign.center,
              style: const TextStyle(color: BunkerColors.gold, fontSize: 14),
            ),
          ]),
        ),
        Expanded(
          child: Container(
            color: BunkerColors.cream,
            child: Stack(children: [
              if (!_failed) WebViewWidget(controller: _controller),
              if (_loading && !_failed)
                const Center(
                  child: CircularProgressIndicator(color: BunkerColors.gold),
                ),
              if (_failed) _errorState(context),
            ]),
          ),
        ),
        Container(
          width: double.infinity,
          color: BunkerColors.black,
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 18),
          child: TextButton(
            onPressed: () =>
                Navigator.pop(context, CalendlyResult.useInternalFlow),
            child: const Text(
              'Prefiero agendar aquí',
              style: TextStyle(
                  color: BunkerColors.gold,
                  fontSize: 16,
                  fontWeight: FontWeight.w600),
            ),
          ),
        ),
      ]),
    );
  }

  Widget _errorState(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.calendar_month_outlined,
                color: BunkerColors.gold, size: 52),
            const SizedBox(height: 16),
            Text('No pudimos cargar el calendario',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            const Text(
              'Revisa tu conexión e inténtalo de nuevo, o agenda '
              'directamente aquí en la app.',
              textAlign: TextAlign.center,
              style: TextStyle(color: BunkerColors.stone),
            ),
            const SizedBox(height: 20),
            ElevatedButton.icon(
              onPressed: _retry,
              icon: const Icon(Icons.refresh),
              label: const Text('REINTENTAR'),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: () =>
                  launchUrl(_uri, mode: LaunchMode.externalApplication),
              icon: const Icon(Icons.open_in_new),
              label: const Text('ABRIR EN EL NAVEGADOR'),
              style: OutlinedButton.styleFrom(
                foregroundColor: BunkerColors.black,
                side: const BorderSide(color: BunkerColors.gold, width: 2),
                padding:
                    const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14)),
              ),
            ),
          ]),
        ),
      );
}
